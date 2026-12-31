## RomM self-tests — the pure-logic half of the RomM stack, run headless with no
## server, no headset and no network.
##
## This project has no test framework and does not want one; what it has is
## probe scenes. This is a probe that asserts instead of printing, and it is the
## one probe worth keeping in the tree: every case below is a bug that actually
## shipped, so the file doubles as the regression record.
##
##     "$godot" --headless --path RetroXR res://Tests/romm_tests.tscn
##
## Exits 0 when everything passes, 1 otherwise, so it can gate a commit.
##
## What is NOT covered, and why: anything that needs a live RomM server
## (sync paging, the delta watermark, download resume) and anything welded to
## the menu's Control tree (_rebuild_romm_rows, which is the merge this most
## wants to test — it reads a dozen view members and cannot be called without a
## built view). Extracting that merge into a pure function is the next step.
extends "res://Tests/test_suite.gd"

const TEST_SYSTEM := "__romm_selftest"

## The player's romm_sync.json as it was before this run touched it.
var _ledger_before := ""


func _ready() -> void:
	# A probe must never hang a headless run. The HTTP cases each cap their own
	# wait as well, because this timer is a SceneTree timer: it only fires while
	# the main loop is running, and a blocking call made ON the main thread would
	# stop the very clock meant to catch it.
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		print("[test] TIMEOUT")
		get_tree().quit(1))

	# Several cases stand up their own RommSaveSync and call save_state() on it,
	# which writes the PLAYER'S real romm_sync.json from that instance's empty
	# tables -- so a run left the ledger holding this file's __resolve_selftest
	# entries and nothing else.
	#
	# That ledger is where a hash-resolved rom id lives, and rom_id_for now falls
	# back to it, so losing it loses the attribution for every game the gamelist
	# cannot answer for. Measured: a run wiped two resolved GameCube ids.
	#
	# Snapshotted whole and put back at the end, the same way the arcade manifest
	# already is.
	_ledger_before = FileAccess.get_file_as_string(RommSaveSync.state_path()) 		if FileAccess.file_exists(RommSaveSync.state_path()) else ""

	_test_pair_url()
	_test_systemid_for()
	_test_partition()
	_test_collapse_by_systemid()
	_test_gbc_platform()
	_test_color_handhelds()
	_test_arcade_boards()
	_test_firmware_index()
	_test_firmware_md5s()
	_test_bios_download_all()
	_test_bios_folder_per_core()
	_test_stale_download_button()
	_test_stale_bios_button()
	_test_stats_unchanged()
	_test_password_not_persisted()
	_test_scopes()
	_test_verify_transfer()
	_test_error_vocabulary()
	_test_cache_paths()
	_test_launch_path()
	_test_scan_roms()
	_test_index_by_basename()
	_test_saves_beside_games()
	_test_arcade_disc_folders()
	_test_archive_plan_prefix()
	_test_region_flags()
	_test_gamelist_removal()
	_test_media_and_cleanup()
	_test_cleanup_gate()
	_test_cleanup_core_dirs()
	_test_bios_folder_rule()
	_test_cleanup_folder_as_file()
	_test_gamelist_bad_paths()
	_test_core_uninstall()
	_test_backup_switch()
	_test_state_schema()
	await _test_disc_folder_single_file()
	await _test_disc_folder_not_fetched_again()
	_test_disc_folder_on_disk()
	_test_disc_count_under_alias()
	await _test_state_upload_body()
	await _test_save_upload_still_works()
	await _test_xbox_archive_upload()
	await _test_state_overwrite_and_delete()
	_test_state_server_only()
	_test_state_restore()
	_test_sync_activity()
	await _test_rom_id_resolve()
	_test_gamelist_one_entry_per_rom()
	_test_gamelist_dedupe()
	_test_collapse_variants()
	_test_ghost_rows()
	_test_sync_stop_announce()
	_test_index_rewrite()
	_test_accent_search()
	await _test_http_stalls()
	_test_rom_hasher()

	_restore_ledger()

	_finish()


## Put the player's sync ledger back byte for byte, including deleting one this
## run created where there was none.
func _restore_ledger() -> void:
	var path := RommSaveSync.state_path()
	if _ledger_before.is_empty():
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("[romm_tests] cannot restore %s" % path)
		return
	f.store_string(_ledger_before)
	f.close()


## Indexing an array that came out shorter than expected is a hard error, which
## aborts the rest of the case function — so one broken assumption takes its
## neighbours' results with it and the run reports fewer cases, not failures.
func _at(arr: Array, i: int) -> Dictionary:
	return arr[i] as Dictionary if i >= 0 and i < arr.size() else {}


# ---------------------------------------------------------------------------
# RommPairUrl — the QR payload parser.
# ---------------------------------------------------------------------------

func _test_pair_url() -> void:
	var scheme := RommPairUrl.parse("http://192.168.0.106:8080/pair?code=MXWT-SDZE")
	_eq(scheme["url"], "http://192.168.0.106:8080", "pair/scheme url")
	_eq(scheme["code"], "MXWT-SDZE", "pair/scheme code")

	# The QR frequently omits the scheme, and keeps the http default that a typed
	# hostname no longer gets — the payload came from the server being looked at,
	# and pairing trades a code for a token rather than sending a password.
	var bare := RommPairUrl.parse("192.168.0.106:8080/pair?code=MXWT-SDZE")
	_eq(bare["url"], "http://192.168.0.106:8080", "pair/schemeless url")
	_eq(bare["code"], "MXWT-SDZE", "pair/schemeless code")

	# A bare code pairs against the configured server.
	var only := RommPairUrl.parse("MXWT-SDZE")
	_eq(only["url"], "", "pair/bare code url")
	_eq(only["code"], "MXWT-SDZE", "pair/bare code code")

	# Shaped like a URL but carrying no host: treating this as a bare code would
	# pair against whatever server happened to be configured and hide the
	# malformed QR behind an unrelated failure.
	var hostless := RommPairUrl.parse("/pair?code=MXWT-SDZE")
	_eq(hostless["code"], "", "pair/hostless rejected")

	_eq(RommPairUrl.parse("https://example.com/hello")["code"], "", "pair/not a romm qr")
	_eq(RommPairUrl.parse("")["code"], "", "pair/empty")
	_eq(RommPairUrl.parse("   ")["code"], "", "pair/whitespace only")

	# Percent-encoding must decode, and decoding must not smuggle in a code the
	# pattern would have rejected.
	_eq(RommPairUrl.parse("http://h:8080/pair?code=AB%2DCD")["code"], "AB-CD", "pair/uri decoded")
	_eq(RommPairUrl.parse("http://h:8080/pair?code=AB%2FCD")["code"],
		"", "pair/decode cannot widen")

	# Fragments and extra query params.
	_eq(RommPairUrl.parse("http://h:8080/pair?x=1&code=ABCD")["code"], "ABCD", "pair/extra query")

	var over := "A".repeat(RommPairUrl.MAX_CODE_LEN + 1)
	_eq(RommPairUrl.parse("http://h:8080/pair?code=" + over)["code"], "", "pair/over-long code")


# ---------------------------------------------------------------------------
# RommPlatforms — slug mapping.
# ---------------------------------------------------------------------------

func _test_systemid_for() -> void:
	_eq(RommPlatforms.systemid_for({"slug": "n64", "fs_slug": "n64"}),
		"n64", "slug/plain n64")

	# The one that shipped wrong: 64DD is its own system, not N64.
	_eq(RommPlatforms.systemid_for({"slug": "64dd", "fs_slug": "n64dd"}),
		"n64dd", "slug/64dd is not n64")

	# The same shape as 64DD: Neo Geo CD used to map to "neogeo", a CARTRIDGE
	# system, so 105 discs spawned as cartridges and neocd — which declares
	# neo_geo_cd as its own systemid — could never be selected for the folder.
	_eq(RommPlatforms.systemid_for({"slug": "neogeocd", "fs_slug": "neogeocd"}),
		"neogeocd", "slug/neogeocd is not neogeo")
	_eq(RommPlatforms.systemid_for({"slug": "neo-geo-cd", "fs_slug": "neo-geo-cd"}),
		"neogeocd", "slug/the hyphenated RomM form too")
	_eq(RommPlatforms.systemid_for({"slug": "neogeo", "fs_slug": "neogeo"}),
		"neogeo", "slug/the cartridge Neo Geo is untouched")

	# The original Xbox, by IGDB's slug and by the folder names people use to keep
	# it apart from the 360 -- which must NOT come along: a 360 library filed under
	# xbox would be a shelf of discs xemu cannot run. It is a system of its own.
	_eq(RommPlatforms.systemid_for({"slug": "xbox", "fs_slug": "xbox"}), "xbox", "slug/the Xbox")
	_eq(RommPlatforms.systemid_for({"slug": "xbox", "fs_slug": "xbox-original"}),
		"xbox", "slug/under the folder name that tells it from the 360")
	_eq(RommPlatforms.systemid_for({"slug": "xbox360", "fs_slug": "xbox360"}),
		"xbox360", "slug/and the 360 is not an Xbox, it is the 360")
	_eq(RommPlatforms.systemid_for({"slug": "xbox360", "fs_slug": "xbox-360"}),
		"xbox360", "slug/the hyphenated 360 folder too")
	_eq(RommPlatforms.systemid_for({"slug": "ps3", "fs_slug": "ps3"}), "ps3", "slug/the PS3")
	_eq(RommPlatforms.systemid_for({"slug": "ps3", "fs_slug": "playstation-3"}),
		"ps3", "slug/the PS3 under its long folder name")

	# fs_slug beats slug — it is the folder the user named themselves.
	_eq(RommPlatforms.systemid_for({"slug": "unknown-thing", "fs_slug": "snes"}),
		"snes", "slug/fs_slug wins")

	# An explicit override beats both, by either key.
	_eq(RommPlatforms.systemid_for({"slug": "weird", "fs_slug": "alsoweird"}, {"weird": "nes"}),
		"nes",
		"slug/override by slug")

	_eq(RommPlatforms.systemid_for({"slug": "nonesuch", "fs_slug": "nope"}), "", "slug/unmappable")

	# JSON nulls arrive from RomM for absent fields; str(null) must not map.
	_eq(RommPlatforms.systemid_for({"slug": null, "fs_slug": null}), "", "slug/null fields")


func _test_partition() -> void:
	var part := RommPlatforms.partition([
		{"slug": "nes", "fs_slug": "nes", "rom_count": 12},
		{"slug": "nonesuch", "fs_slug": "nope", "rom_count": 5},
		{"slug": "snes", "fs_slug": "snes", "rom_count": 0},      # empty, dropped
		{"slug": "gb", "fs_slug": "gb", "rom_count": null},        # null, dropped
	])
	_eq(part["mapped"].size(), 1, "partition/mapped")
	_eq(part["unmapped"].size(), 1, "partition/unmapped")
	_eq(str((part["mapped"][0] as Dictionary)["systemid"]), "nes", "partition/systemid stamped")


func _test_collapse_by_systemid() -> void:
	# snes/sfc/sgb all map to super_nes. Before the fix the dict build kept
	# whichever came last, so the winner depended on the server's array order.
	var a := {"slug": "snes", "systemid": "snes", "rom_count": 3512}
	var b := {"slug": "sgb", "systemid": "snes", "rom_count": 42}

	var forward := RommPlatforms.collapse_by_systemid([a, b])
	var reverse := RommPlatforms.collapse_by_systemid([b, a])

	_eq((forward["platforms"] as Dictionary).size(), 1, "collapse/one tile per systemid")
	_eq(str(((forward["platforms"] as Dictionary)["snes"] as Dictionary)["slug"]),
		"snes", "collapse/biggest wins")
	_eq(str(((reverse["platforms"] as Dictionary)["snes"] as Dictionary)["slug"]),
		"snes", "collapse/order independent")

	# The loser is reported, not dropped on the floor.
	_eq((forward["shadowed"] as Array).size(), 1, "collapse/loser reported")
	_eq(str(((forward["shadowed"] as Array)[0] as Dictionary)["slug"]),
		"sgb", "collapse/loser identity")
	_eq((reverse["shadowed"] as Array).size(), 1, "collapse/loser reported either order")

	# Distinct systemids never contend.
	var many := RommPlatforms.collapse_by_systemid([
		{"slug": "nes", "systemid": "nes", "rom_count": 1},
		{"slug": "gb", "systemid": "gb", "rom_count": 1},
	])
	_eq((many["platforms"] as Dictionary).size(), 2, "collapse/distinct kept")
	_eq((many["shadowed"] as Array).size(), 0, "collapse/no false shadow")


func _test_gbc_platform() -> void:
	# A RomM gbc library used to map onto "gb", lose collapse_by_systemid to the
	# bigger Game Boy library, and land in the unmapped list: 1439 games with no
	# tile. It is a secondary platform of the Game Boy cores now.
	_eq(RommPlatforms.systemid_for({"slug": "gbc", "fs_slug": "gbc"}), "gbc",
		"gbc/RomM's Game Boy Color is not filed under gb")
	var both := RommPlatforms.collapse_by_systemid(RommPlatforms.partition([
		{"slug": "gb", "fs_slug": "gb", "rom_count": 1616},
		{"slug": "gbc", "fs_slug": "gbc", "rom_count": 1439},
	])["mapped"])
	_eq((both["platforms"] as Dictionary).size(), 2, "gbc/a tile beside the Game Boy's")
	_eq((both["shadowed"] as Array).size(), 0, "gbc/and not shadowed by it")

	var info := SystemInfo.for_system("gbc")
	_ok(info != null and info.systemid == "gbc", "gbc/there is a SystemInfo row")
	_eq(SystemIds.systemid_for_folder("gbc"), "gbc", "gbc/its folder is its own, not a gb alias")

	var db := CoreInfoDatabase.shared()
	for core: String in ["gambatte", "sameboy", "mgba"]:
		var entry: Dictionary = db.get_by_core_name(core)
		_ok("gbc" in CoreInfoDatabase.systemids_of(entry),
			"gbc/%s serves it, which is what makes the tile" % core)

	_ok(SystemIcons.has_icon("gbc"), "gbc/it has console art rather than the fallback")
	_ok(SystemIcons.has_content_icon("gbc"), "gbc/and its own cartridge art")
	_ok(GbCartShell.is_shell("gbc"), "gbc/its cartridge spawns as the Game Boy shell")
	_ok(MediaDimensions.CART_SIZES.get("gbc") == MediaDimensions.CART_SIZES.get("gb"),
		"gbc/at the Game Boy cartridge's size")
	_ok(not SystemModelRegistry.rows_for("gbc").is_empty(), "gbc/a handheld is offered for it")
	_ok(SystemModelRegistry.platform_is_handheld("gbc"), "gbc/and it is a handheld")
	# Its own shell, which it did not always have: it wore the Game Boy's, whose
	# panel is the DMG's four-green filter, so every Color game was drawn in them.
	var gbc_row := SystemModelRegistry.resolve("", "gbc")
	var gbc_model := SystemModelRegistry.instantiate(gbc_row)
	_ok(gbc_model is RetroSystemModelGameBoyColor, "gbc/that handheld is a Game Boy Color",
		str(gbc_row.get("scene", "")))
	_ok(gbc_model != null and gbc_model.get("_lcd_shader") != RetroSystemModelGameBoy.LCD_SHADER,
		"gbc/whose panel is not the Game Boy's four greens")
	# The infrared window, which is what its top edge has that no Game Boy's does:
	# standing out of that edge, in front of the mouth the cartridge goes in at.
	if gbc_model != null:
		var gbc_body := gbc_model.get_node_or_null("HandheldBody") as MeshInstance3D
		var gbc_ir := gbc_model.get_node_or_null("IrWindow") as MeshInstance3D
		var gbc_mouth := gbc_model.get_node_or_null("CardSlotMouth") as MeshInstance3D
		_ok(gbc_body != null and gbc_ir != null and gbc_mouth != null, "gbc/it has an infrared window")
		if gbc_body != null and gbc_ir != null and gbc_mouth != null:
			var top_edge: float = -(gbc_body.mesh as BoxMesh).size.z * 0.5
			var ir_box: AABB = gbc_ir.transform * gbc_ir.get_aabb()
			var mouth_box: AABB = gbc_mouth.transform * gbc_mouth.get_aabb()
			_ok(ir_box.position.z < top_edge and ir_box.end.z > top_edge,
				"gbc/on the top edge", "z %s .. %s, edge %s" % [ir_box.position.z, ir_box.end.z, top_edge])
			_ok(ir_box.position.y > mouth_box.end.y, "gbc/in front of the cartridge slot",
				"window from y %s, slot to y %s" % [ir_box.position.y, mouth_box.end.y])
		gbc_model.free()
	_eq(ScreenscraperSystems.get_systemeid("gbc"), 10, "gbc/ScreenScraper's own platform")
	_eq(RaConsoles.for_systemid("gbc"), 6, "gbc/RetroAchievements' own console")

	# The tiles' names: the Game Boy cores call their platform "Game Boy/Game Boy
	# Color", which stopped being true when Game Boy Color got a tile of its own.
	_eq(db.get_systemname_for_id("gb"), "Game Boy", "gbc/the Game Boy tile names one machine")
	_eq(db.get_systemname_for_id("gbc"), "Game Boy Color", "gbc/and its own tile the other")

	# Every core that runs Game Boy ROMs and takes a .gbc is on the Game Boy
	# Color tile too. Derived from the database rather than listed, so a core
	# added later without the declaration fails here instead of going missing.
	var missed: Array[String] = []
	for entry: Dictionary in db.cores:
		var sids := CoreInfoDatabase.systemids_of(entry)
		var exts := str(entry.get("supported_extensions", "")).split("|")
		if "gb" in sids and "gbc" in exts and not ("gbc" in sids):
			missed.append(str(entry.get("core_name", "")))
	_ok(missed.is_empty(), "gbc/every Game Boy core that takes .gbc serves it", str(missed))

	# A platform added on cores already installed gets a default without the
	# Cores panel being opened -- the purple Game Boy Color tile.
	var defaults := CoreDefaults.new()
	defaults.set_default_core("gb", "gambatte")
	var adopted := defaults.adopt_missing(db, PackedStringArray(["gambatte"]))
	_ok("gbc" in adopted, "gbc/an installed Game Boy core gives it a default", str(adopted))
	_eq(defaults.get_default_core("gbc"), "gambatte", "gbc/that core")
	_eq(defaults.get_default_core("gb"), "gambatte", "gbc/an existing default is left alone")
	_ok(defaults.adopt_missing(db, PackedStringArray(["gambatte"])).is_empty(),
		"gbc/and a second pass adopts nothing")


func _test_color_handhelds() -> void:
	# The Game Boy Color's split, for the other two handhelds that had one. Each
	# RomM library folded into its parent's systemid lost collapse_by_systemid to
	# the bigger one: WonderSwan Color's 95 games, and the Neo Geo Pocket's own
	# 11 -- there the Color was the bigger library, so the MONO tile vanished.
	var db := CoreInfoDatabase.shared()
	for c: Array in [
			["wonderswan", "wonderswancolor", "wonderswan-color", "wsc", "WonderSwan", "WonderSwan Color", 46, 53],
			["ngp", "ngpc", "neo-geo-pocket-color", "ngc", "Neo Geo Pocket", "Neo Geo Pocket Color", 82, 14]]:
		var parent: String = c[0]
		var color: String = c[1]
		_eq(RommPlatforms.systemid_for({"slug": c[2], "fs_slug": color}), color,
			"%s/RomM's Color library is not filed under %s" % [color, parent])
		var both := RommPlatforms.collapse_by_systemid(RommPlatforms.partition([
			{"slug": parent, "fs_slug": parent, "rom_count": 11},
			{"slug": c[2], "fs_slug": color, "rom_count": 119},
		])["mapped"])
		_eq((both["platforms"] as Dictionary).size(), 2, "%s/a tile beside %s's" % [color, parent])
		_eq((both["shadowed"] as Array).size(), 0, "%s/and neither shadows the other" % color)

		var info := SystemInfo.for_system(color)
		_ok(info != null and info.systemid == color, "%s/there is a SystemInfo row" % color)
		_eq(SystemIds.systemid_for_folder(color), color, "%s/its folder is its own" % color)
		_eq(db.get_systemname_for_id(parent), c[4], "%s/the parent tile names one machine" % color)
		_eq(db.get_systemname_for_id(color), c[5], "%s/and its own tile the other" % color)

		# Every core that runs the parent's ROMs and takes the Color's extension
		# serves it -- derived, so a core added later without it fails here.
		var serving: Array[String] = []
		var missed: Array[String] = []
		for entry: Dictionary in db.cores:
			var sids := CoreInfoDatabase.systemids_of(entry)
			var exts := str(entry.get("supported_extensions", "")).split("|")
			if parent in sids and str(c[3]) in exts:
				if color in sids:
					serving.append(str(entry.get("core_name", "")))
				else:
					missed.append(str(entry.get("core_name", "")))
		_ok(not serving.is_empty() and missed.is_empty(),
			"%s/every %s core that takes .%s serves it" % [color, parent, c[3]],
			"serving %s, missed %s" % [serving, missed])

		_ok(SystemIcons.has_icon(color), "%s/it has console art rather than the fallback" % color)
		_ok(SystemIcons.has_content_icon(color), "%s/and its own cartridge art" % color)
		_ok(SystemModelRegistry.platform_is_handheld(color), "%s/a handheld is offered for it" % color)
		_ok(MediaDimensions.CART_SIZES.get(color) == MediaDimensions.CART_SIZES.get(parent),
			"%s/at its parent's cartridge size" % color)
		_eq(ScreenscraperSystems.get_systemeid(color), c[6], "%s/ScreenScraper's own platform" % color)
		_eq(RaConsoles.for_systemid(color), c[7], "%s/RetroAchievements' console" % color)

		var defaults := CoreDefaults.new()
		var core: String = CoreRecommendations.core_for(parent)
		defaults.adopt_missing(db, PackedStringArray([core]))
		_eq(defaults.get_default_core(color), core, "%s/an installed %s core gives it a default" % [color, parent])


func _test_arcade_boards() -> void:
	# NAOMI and Atomiswave were filed under mame, lost collapse_by_systemid to the
	# MAME library and went unmapped -- and MAME is not what runs them. Each is a
	# secondary platform of flycast now, and NAOMI 2 with them.
	var db := CoreInfoDatabase.shared()
	for c: Array in [["naomi", "NAOMI", 56], ["naomi2", "NAOMI 2", 230], ["atomiswave", "Atomiswave", 53]]:
		var sid: String = c[0]
		_eq(RommPlatforms.systemid_for({"slug": sid, "fs_slug": sid}), sid, "%s/RomM's library is not filed under mame" % sid)
		var beside := RommPlatforms.collapse_by_systemid(RommPlatforms.partition([
			{"slug": "mame-libretro", "fs_slug": "mame-libretro", "rom_count": 4738},
			{"slug": sid, "fs_slug": sid, "rom_count": 128},
		])["mapped"])
		_eq((beside["shadowed"] as Array).size(), 0, "%s/and not shadowed by the MAME library" % sid)

		var info := SystemInfo.for_system(sid)
		_ok(info != null and info.systemid == sid, "%s/there is a SystemInfo row" % sid)
		_eq(SystemIds.systemid_for_folder(sid), sid, "%s/its folder is its own" % sid)
		_eq(db.get_systemname_for_id(sid), c[1], "%s/its tile's name" % sid)
		_ok(sid in CoreInfoDatabase.systemids_of(db.get_by_core_name("flycast")),
			"%s/flycast serves it, which is what makes the tile" % sid)
		_ok(SystemIcons.has_icon(sid), "%s/it has console art rather than the fallback" % sid)
		_ok(SystemIcons.has_content_icon(sid), "%s/and its own cartridge art" % sid)
		_eq(ScreenscraperSystems.get_systemeid(sid), c[2], "%s/ScreenScraper's own platform" % sid)
		var defaults := CoreDefaults.new()
		defaults.adopt_missing(db, PackedStringArray(["flycast"]))
		_eq(defaults.get_default_core(sid), "flycast", "%s/an installed flycast gives it a default" % sid)
	_ok("naomi" in CoreInfoDatabase.systemids_of(db.get_by_core_name("flycast_gles2")),
		"naomi/flycast_gles2 serves it too")


# ---------------------------------------------------------------------------
# RommFirmware — the two indexes over the server's firmware list.
#
# The PS2 BIOS shipped invisible: both PS2 cores declare a FOLDER ("pcsx2/bios")
# rather than a filename, so the by-name join had nothing to match and 68 files
# sitting on the server were never offered. The platform index is the fix, and
# `file_path` — which the indexer used to discard — is the only key it has.
# ---------------------------------------------------------------------------

func _test_firmware_index() -> void:
	_eq(RommFirmware.platform_slug_from_path("bios/ps2"), "ps2", "fw/slug from path")
	_eq(RommFirmware.platform_slug_from_path("bios/ps2/"), "ps2", "fw/slug trailing slash")
	_eq(RommFirmware.platform_slug_from_path("bios\\ps2"), "ps2", "fw/slug backslashes")
	_eq(RommFirmware.platform_slug_from_path("bios/PS2"), "ps2", "fw/slug cased")
	# A bare name is not a folder. Reading one as a slug would file every loose
	# firmware under whatever platform its filename happened to resemble.
	_eq(RommFirmware.platform_slug_from_path("ps2"), "", "fw/slug needs a folder")
	_eq(RommFirmware.platform_slug_from_path(""), "", "fw/slug empty")

	var fw := RommFirmware.new()
	fw.config = RommConfig.new()
	# _index and _loaded are reached into directly: the only public route to them
	# is refresh(), which needs a server.
	fw._index([
		{"id": 7, "file_name": "ps2-0120a-20000902.bin", "file_path": "bios/ps2",
			"file_size_bytes": 4194304, "md5_hash": "8DB2FBBAC7413BF3E7154C1E0715E565"},
		{"id": 3, "file_name": "ps2-0100j-20000117.bin", "file_path": "bios/ps2",
			"file_size_bytes": 4194304, "md5_hash": "acf4730ceb38ac9d8c7d8e21f2614600"},
		{"id": 9, "file_name": "scph5500.bin", "file_path": "bios/psx",
			"file_size_bytes": 524288, "md5_hash": ""},
		# On the server's books but not on its disk — offering it would 404.
		{"id": 11, "file_name": "ps2-0101j-20000217.bin", "file_path": "bios/ps2",
			"file_size_bytes": 4194304, "missing_from_fs": true},
		# An unmappable folder must not become its own bucket keyed on "".
		{"id": 12, "file_name": "mystery.rom", "file_path": "bios/nonesuch",
			"file_size_bytes": 1024},
	])
	fw._loaded = true

	var ps2: Array = fw.find_for_system("ps2")
	_eq(ps2.size(), 2, "fw/platform index size")
	_eq(str(_at(ps2, 0).get("file_name", "")), "ps2-0100j-20000117.bin", "fw/name sorted")
	_eq(fw.find_for_system("psx").size(), 1, "fw/other platform")
	_eq(fw.find_for_system("").size(), 0, "fw/unmapped is not a bucket")
	_eq(fw.find_for_system("gc").size(), 0, "fw/no such system")

	# The by-name index still works, and now carries the system with it.
	var hit := fw.find("scph5500.bin")
	_eq(int(hit.get("id", 0)), 9, "fw/by name id")
	_eq(str(hit.get("systemid", "")), "psx", "fw/by name stamps systemid")
	# Declared nested and stored flat, cased differently — the shipped case.
	_eq(int(fw.find("Machines/PS2-0120A-20000902.BIN").get("id", 0)),
		7, "fw/by name is basename+caseless")

	# md5 is compared against FileAccess.get_md5, which is lowercase.
	_eq(str(_at(ps2, 1).get("md5", "")), "8db2fbbac7413bf3e7154c1e0715e565",
		"fw/md5 lowercased")

	# A missing file is absent from BOTH indexes, not just the one it was
	# filtered out of.
	_eq(fw.find("ps2-0101j-20000217.bin").is_empty(),
		true, "fw/missing from fs excluded by name")

	# Re-listing replaces; a server that lost a file must not keep serving it out
	# of a stale platform bucket.
	fw._index([
		{"id": 3, "file_name": "ps2-0100j-20000117.bin", "file_path": "bios/ps2",
			"file_size_bytes": 4194304},
	])
	_eq(fw.find_for_system("ps2").size(), 1, "fw/reindex replaces")
	_eq(fw.find_for_system("psx").size(), 0, "fw/reindex clears other platforms")

	fw.free()


## A .info may list several good versions of one file, and any of them is the right file. Only the first was read once,
## so a good syscard2.pce v2.1 showed as a wrong file.
func _test_firmware_md5s() -> void:
	var a := "a".repeat(32)
	var b := "B".repeat(32)
	var got := FirmwareRequirements.parse_notes_md5(
		"(!) one.bin (md5): %s|(!) dir/My Rom.bin (md5): %s (v2.0), %s (v2.1)|(!) none.bin (md5): soon|a note" % [a, a, b])
	_eq(Array(got.get("one.bin", [])), [a], "md5s/a single hash")
	_eq(Array(got.get("dir/My Rom.bin", [])), [a, b.to_lower()], "md5s/every hash of a line, lowercased")
	_eq(got.size(), 2, "md5s/a line with no hash names nothing")

	var card: Dictionary = {}
	for req: Dictionary in FirmwareRequirements.for_core("mednafen_saturn"):
		if str(req["path"]) == "mpeg_card.bin":
			card = req
	_eq(Array(card.get("md5s", [])).size(), 8, "md5s/the Saturn's Video CD Card lists its eight versions")

	var path := "user://firmware_md5s_test.bin"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("a card")
	f.close()
	var real := FileAccess.get_md5(path)
	var S := FirmwareState.Status
	var state := FirmwareState.new()
	var req := {"path": "x.bin", "optional": true, "md5s": PackedStringArray([a, real])}
	_eq(int(state._status_for("fakecore", req, path)), int(S.PRESENT), "md5s/the second version listed is the right file")
	req["md5s"] = PackedStringArray([a])
	_eq(int(state._status_for("fakecore", req, path)), int(S.MISMATCH), "md5s/a version not listed is a wrong file")
	req["md5s"] = PackedStringArray()
	_eq(int(state._status_for("fakecore", req, path)), int(S.PRESENT), "md5s/no hash listed, nothing to disagree with")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## The BIOS page's Download all, one per core section: what it would fetch (only plain files that are MISSING here and
## that RomM holds -- never a folder, a file already there, or a MISMATCH somebody put there), the header that carries it,
## and that the first press only ARMS it (a second one downloads; no case presses it, there is no server).
func _test_bios_download_all() -> void:
	var fw := RommFirmware.new()
	fw.config = RommConfig.new()
	fw._index([
		{"id": 1, "file_name": "have.bin", "file_path": "bios/psx", "file_size_bytes": 1000},
		{"id": 2, "file_name": "need_a.bin", "file_path": "bios/psx", "file_size_bytes": 2000},
		{"id": 3, "file_name": "need_b.bin", "file_path": "bios/psx", "file_size_bytes": 3000},
		{"id": 4, "file_name": "wrong.bin", "file_path": "bios/psx", "file_size_bytes": 4000},
		# Named like the folder requirement below, so only the folder rule keeps it out.
		{"id": 5, "file_name": "bios", "file_path": "bios/psx", "file_size_bytes": 6000},
	])
	fw._loaded = true
	var cfg := RommConfig.new()
	cfg.enabled = true
	cfg.base_url = "http://romm.invalid"
	cfg.token = "t"

	var view := SpawnMenuCoresView.new()
	view.romm_firmware = fw
	view.romm_config = cfg
	add_child(view)
	var S := FirmwareState.Status
	var fake_rows: Array[Dictionary] = [
		{"path": "have.bin", "status": S.PRESENT, "core_name": "fakecore"},
		{"path": "need_a.bin", "status": S.MISSING_REQUIRED, "core_name": "fakecore"},
		{"path": "need_b.bin", "status": S.MISSING_OPTIONAL, "core_name": "fakecore"},
		{"path": "wrong.bin", "status": S.MISMATCH, "core_name": "fakecore"},
		{"path": "pcsx2/bios", "status": S.MISSING_REQUIRED, "is_dir": true, "core_name": "fakecore"},
		{"path": "not_on_romm.bin", "status": S.MISSING_REQUIRED, "core_name": "fakecore"},
	]
	view._bios_row_cache["fakecore"] = fake_rows
	var out: Array[Dictionary] = view._bios_outstanding_for("fakecore")
	var names: Array = []
	for e: Dictionary in out:
		names.append(str(e["path"]).get_file())
	names.sort()
	_eq(names, ["need_a.bin", "need_b.bin"], "bios_all/only what is missing here and on RomM (a present file, a mismatch, a folder and a file RomM lacks are out)")

	var head: Control = view._build_bios_section_header("fakecore", "Fake Core")
	var btn := _first_button(head)
	_ok(btn != null and btn.text.contains("Download all 2") and btn.text.contains(String.humanize_size(5000)),
		"bios_all/the header's button says how many files and how many bytes", btn.text if btn != null else "no button")
	var lone: Control = view._build_bios_section_header("fakecore", "")
	_ok(lone != null and _first_button(lone) != null, "bios_all/a single-core system has the button too, with no title")
	# Nothing to fetch with RomM connected: the button stays, off, and says why. Without a title it is still a header.
	var done_rows: Array[Dictionary] = [{"path": "have.bin", "status": S.PRESENT, "core_name": "done"}]
	view._bios_row_cache["done"] = done_rows
	var idle := _first_button(view._build_bios_section_header("done", ""))
	_ok(idle != null and idle.disabled and idle.text.contains("all installed"), "bios_all/everything installed: the button is there, off, and says so", idle.text if idle != null else "no button")
	var elsewhere_rows: Array[Dictionary] = [{"path": "not_on_romm.bin", "status": S.MISSING_REQUIRED, "core_name": "elsewhere"}]
	view._bios_row_cache["elsewhere"] = elsewhere_rows
	var absent := _first_button(view._build_bios_section_header("elsewhere", "Else"))
	_ok(absent != null and absent.disabled and absent.text.contains("not on RomM"), "bios_all/missing but not on RomM: off, and says so", absent.text if absent != null else "no button")
	# RomM not connected: nothing is on offer, so there is no button and, without a title, no header.
	view.romm_config = RommConfig.new()
	_eq(view._bios_outstanding_for("fakecore").size(), 0, "bios_all/no RomM, nothing to download")
	_eq(view._build_bios_section_header("fakecore", ""), null, "bios_all/no RomM and no title: no header")
	_eq(_first_button(view._build_bios_section_header("fakecore", "Fake Core")), null, "bios_all/no RomM: a title and no button")
	view.romm_config = cfg

	# The press needs the installer, which a bare view has not got (and which a machine without the archive extension cannot build).
	var installer: Node = FirmwareInstaller.new()
	view._firmware_installer = installer
	view.add_child(installer)
	btn.pressed.emit()
	_ok(view._bios_all_armed == "fakecore" and btn.text.contains("Confirm") and not view._firmware_installer.is_busy(),
		"bios_all/the first press only asks: it arms, repaints the button and downloads nothing", btn.text)
	_eq(view._firmware_installer.queued_count(), 0, "bios_all/and nothing is queued by it")

	view.queue_free()
	fw.free()


## The BIOS page names each core's own folder. It said system/<core> once for the
## page, and a player put a PS2 BIOS in system/pcsx2/bios for ARMSX2 (issue 40).
func _test_bios_folder_per_core() -> void:
	var view := SpawnMenuCoresView.new()
	add_child(view)
	view._bios_cores_by_system = {"ps2": [
		{"core_name": "armsx2", "display_name": "ARMSX2"},
		{"core_name": "pcee2", "display_name": "PCEE2"},
	]}
	var box := VBoxContainer.new()
	view.add_child(box)
	view._populate_bios_detail("ps2", box)
	var folders: Array = []
	for node: Node in box.find_children("*", "Label", true, false):
		if (node as Label).text.begins_with("Files go in:"):
			folders.append((node as Label).text.get_slice("  ", 1))
	_eq(folders, [CoreDownloadManager.default_system_dir("armsx2") + "/",
		CoreDownloadManager.default_system_dir("pcee2") + "/"],
		"bios_folder/each core on the page names its own folder, with no placeholder")
	view.queue_free()


## A core's row is freed with its detail page while its job waits in the queue;
## the job starting later must not assign the freed button to a typed var
## (2026-11-07: "Trying to assign invalid previously freed instance").
func _test_stale_download_button() -> void:
	var view := SpawnMenuCoresView.new()
	add_child(view)
	var gone := Button.new()
	view._download_widgets["fakecore"] = {"button": gone}
	gone.free()
	view._refresh_download_button("fakecore")
	_ok(not view._download_widgets.has("fakecore"), "dl_button/a freed row's button is dropped, not assigned")
	view.queue_free()


## Progress for a system file whose row was freed mid-download must not touch the freed button.
func _test_stale_bios_button() -> void:
	var view := SpawnMenuCoresView.new()
	add_child(view)
	var key := "bios:pack:fakecore:fakepack"
	var gone := Button.new()
	view._bios_job_buttons[key] = gone
	gone.free()
	view._on_firmware_started(key, "Fake", 100)
	view._on_firmware_progress(key, 50, 100)
	_eq(str(Activity.job(key).get("figure", "")), "50%", "bios_button/progress still reaches the Activity page once its row is freed")
	view._on_firmware_unpacking(key, 1, 4)
	_eq(str(Activity.job(key).get("figure", "")), "1 / 4 files", "bios_button/and so does unpacking")

	# A rebuilt row shows the percentage.
	var row: Control = view._build_bios_download_row(key, "Fake", "", false, "", func(_k: String) -> void: pass,
		func(_k: String) -> bool: return true, func(_k: String) -> void: pass)
	view._on_firmware_progress(key, 75, 100)
	_eq(_first_button(row).text, "75%", "bios_button/a row rebuilt mid-download shows the percentage")
	view._on_firmware_cancelled(key)
	row.free()
	view.queue_free()


func _first_button(node: Node) -> Button:
	if node == null:
		return null
	if node is Button:
		return node as Button
	for child in node.get_children():
		var found := _first_button(child)
		if found != null:
			return found
	return null


# ---------------------------------------------------------------------------
# RommConfig — the "did the library move?" fingerprint.
# ---------------------------------------------------------------------------

func _test_stats_unchanged() -> void:
	var cfg := RommConfig.new()
	var stats := {"ROMS": 171148, "PLATFORMS": 54, "TOTAL_FILESIZE_BYTES": 13522092343348}

	# No baseline means "assume it moved" — never skip the first sync.
	cfg.last_stats = {}
	_ok(not cfg.stats_unchanged(stats), "stats/no baseline is changed")

	cfg.last_stats = stats.duplicate()
	_ok(cfg.stats_unchanged(stats), "stats/identical is unchanged")

	# An empty reading is not evidence of sameness.
	_ok(not cfg.stats_unchanged({}), "stats/empty reading is changed")

	for key: String in ["ROMS", "PLATFORMS", "TOTAL_FILESIZE_BYTES"]:
		var moved := stats.duplicate()
		moved[key] = int(moved[key]) + 1
		_ok(not cfg.stats_unchanged(moved), "stats/%s move is seen" % key)


# ---------------------------------------------------------------------------
# Scopes — what the server says these credentials may do.
#
# The shipped bug: scopes were never read back at all, and a token RetroXR
# minted itself asked for three read scopes, so save/state upload could not
# work however the server was configured. Reported as being stuck unable to
# upload saves after widening the scopes server-side.
#
# The asymmetry below is the whole design: UNKNOWN must permit, because a token
# without me.read cannot answer the question and uploads fine today.
# ---------------------------------------------------------------------------

## The password is session-only, the same rule RaConfig applies. A leaked token
## can be revoked from the server; a leaked password cannot.
func _test_password_not_persisted() -> void:
	var cfg := RommConfig.new()
	cfg.base_url = "http://example.invalid"
	cfg.enabled = true
	cfg.auth_mode = RommConfig.AUTH_BASIC
	cfg.username = "player"
	cfg.password = "hunter2"

	_ok(cfg.is_configured(), "auth/basic is configured while the password is held")
	_ok(cfg.auth_header().contains(Marshalls.utf8_to_base64("player:hunter2")),
		"auth/the header carries it in session")

	# What a restart leaves: the username survives, the password does not, and a
	# half-configured basic login must not report itself ready.
	var reloaded := RommConfig.new()
	reloaded.base_url = cfg.base_url
	reloaded.enabled = true
	reloaded.auth_mode = RommConfig.AUTH_BASIC
	reloaded.username = cfg.username
	_ok(reloaded.password.is_empty(), "auth/a restart drops the password")
	_ok(not reloaded.is_configured(), "auth/and is not reported as configured")

	# A bare hostname must not become http: basic sign-in puts the password in
	# every request header, so the default scheme decides whether it crosses the
	# network in the clear.
	_eq(RommConfig.normalize_url("romm.local:8080"),
		"https://romm.local:8080", "auth/a bare host defaults to https")
	_eq(RommConfig.normalize_url("http://192.168.1.9"),
		"http://192.168.1.9", "auth/an explicit http scheme is kept")
	_eq(RommConfig.normalize_url("https://romm.example/"),
		"https://romm.example", "auth/trailing slashes still go")

	var plain := RommConfig.new()
	plain.base_url = RommConfig.normalize_url("http://192.168.1.9")
	_ok(not plain.is_encrypted(), "auth/plain http reports unencrypted")
	var tls := RommConfig.new()
	tls.base_url = RommConfig.normalize_url("romm.example")
	_ok(tls.is_encrypted(), "auth/https reports encrypted")
	_ok(RommConfig.new().is_encrypted(), "auth/an unset server is not a warning")


func _test_scopes() -> void:
	var cfg := RommConfig.new()

	_ok(not cfg.knows_scopes(), "scopes/unknown at rest")
	_ok(cfg.can_upload(), "scopes/unknown may upload")

	cfg.set_scopes(PackedStringArray(["roms.read", "platforms.read"]))
	_ok(cfg.knows_scopes(), "scopes/known once answered")
	_ok(not cfg.can_upload(), "scopes/read-only cannot upload")
	_ok(cfg.has_scope("roms.read") and not cfg.has_scope("assets.write"),
		"scopes/has_scope reads the list")
	_ok(not cfg.scopes_checked_at.is_empty(), "scopes/answer is stamped")

	cfg.set_scopes(PackedStringArray(["roms.read", "assets.write"]))
	_ok(cfg.can_upload(), "scopes/write grant permits upload")

	# Clearing goes back to unknown, not to "denied" — this is what a changed
	# token leaves behind, and it must not stop a working device uploading.
	cfg.set_scopes(PackedStringArray())
	_ok(not cfg.knows_scopes() and cfg.can_upload(), "scopes/cleared is unknown")
	_ok(cfg.scopes_checked_at.is_empty(), "scopes/cleared drops the stamp")

	# The mint list must actually cover what the app does, or the token it
	# creates repeats the shipped bug.
	_ok(RommClient.WANTED_SCOPES.has(RommClient.SCOPE_UPLOAD), "scopes/mint asks for upload")
	_ok(RommClient.WANTED_SCOPES.has("me.read"), "scopes/mint asks for me.read")

	# Round trip through the file, since this is persisted state now.
	var cfg2 := RommConfig.new()
	cfg2.set_scopes(PackedStringArray(["assets.write", "me.read"]))
	var json: Dictionary = JSON.parse_string(JSON.stringify({
		"scopes": cfg2.scopes, "scopes_checked_at": cfg2.scopes_checked_at,
	}))
	var cfg3 := RommConfig.new()
	cfg3.set_scopes(PackedStringArray(json["scopes"]))
	_ok(cfg3.can_upload() and cfg3.knows_scopes(), "scopes/survive a JSON round trip")


# ---------------------------------------------------------------------------
# RommDownloader.verify_transfer — is what landed on disk the whole body?
#
# The shipped bug: this compared the .part against the catalog's fs_size_bytes.
# For a "folder as file" ROM the server has no such file to send and streams a
# zip it builds around the members, which is larger than their sum by its own
# headers — so the check could never pass, and a download that genuinely
# finished was deleted and retried three times before going terminal. Reported
# as "downloads to 100%, then fails, for all the retries".
# ---------------------------------------------------------------------------

func _test_verify_transfer() -> void:
	var V: Callable = RommDownloader.verify_transfer

	# A plain, complete file: the response's own length is what it is judged on.
	_eq(V.call(0, 200, 1000, 1000, 1000, false), "", "verify/exact length ok")
	# Truncated. HTTPClient cannot distinguish this from a clean finish, so this
	# check is the only thing that catches it.
	_ok(not V.call(0, 200, 1000, 940, 1000, false).is_empty(), "verify/short body caught")

	# THE BUG: a generated zip is bigger than the ROM the catalog describes, and
	# the server sent no length to check it against. It must still pass.
	_eq(V.call(0, 200, 0, 214223188, 214222438, true),
		"", "verify/streamed zip larger than fs_size_bytes")
	# And a raw streamed file with no length still falls back to fs_size_bytes.
	_ok(not V.call(0, 200, 0, 940, 1000, false).is_empty(),
		"verify/streamed raw file still checked")
	_eq(V.call(0, 200, 0, 1000, 1000, false), "", "verify/streamed raw file complete")

	# A served length always wins over fs_size_bytes — a zip whose body length IS
	# known must be judged on it, not on the members' sum.
	_eq(V.call(0, 200, 214223188, 214223188, 214222438, true),
		"", "verify/served length beats fs_size_bytes")

	# Resume honoured: 206, and have + served is the whole file.
	_eq(V.call(400, 206, 600, 1000, 1000, false), "", "verify/206 resume ok")
	_ok(not V.call(400, 206, 600, 900, 1000, false).is_empty(), "verify/206 resume short caught")

	# Resume IGNORED: 200 with a partial already on disk means the whole body was
	# appended onto it. have + served then equals the corrupt length, so nothing
	# downstream can catch it — this rule is the only guard.
	_ok(not V.call(400, 200, 1000, 1400, 1000, false).is_empty(), "verify/range ignored caught")
	_eq(V.call(400, 200, 1000, 1400, 1000, false),
		"The server did not resume the download", "verify/range ignored names itself")
	# Not a resume, so a 200 is simply the normal case.
	_eq(V.call(0, 200, 1000, 1000, 1000, false), "", "verify/200 with no partial is fine")

	# Nothing to check against at all: no served length, no catalog size. Passing
	# is the only option — failing here would block every unsized transfer.
	_eq(V.call(0, 200, 0, 1234, 0, false), "", "verify/no oracle passes")

	# A mismatch that rounds to the same words must print exact bytes, or it
	# reports "204 MB of 204 MB" and reads as a broken message rather than a real
	# difference — which is exactly the scale a zip's headers add.
	var near: String = V.call(0, 200, 214222438, 214223188, 0, false)
	_ok(near.contains("214223188") and near.contains("214222438"),
		"verify/near-miss reports exact bytes", near)
	# A difference big enough to render differently keeps the readable form.
	var far: String = V.call(0, 200, 3300000000, 1100000000, 0, false)
	_ok(far.contains("GB"), "verify/wide miss stays human", far)


# ---------------------------------------------------------------------------
# RommCacheManifest — path handling. A key derived from a server-supplied name
# is the classic traversal hole.
# ---------------------------------------------------------------------------

func _test_cache_paths() -> void:
	var root := RomLibrary.default_roms_root()
	_eq(RommCacheManifest.relative_path("nes", root.path_join("nes").path_join("Game.nes")),
		"Game.nes",
		"cache/relative strips the system dir")

	var key := RommCacheManifest.make_key("nes", "Game.nes")
	_ok(key.contains("nes"), "cache/key carries the system", key)
	_ok(key == RommCacheManifest.make_key("nes", "Game.nes"), "cache/key is stable")
	_ok(RommCacheManifest.make_key("nes", "Game.nes") != RommCacheManifest.make_key("snes", "Game.nes"),
		"cache/key separates systems")

	# A traversing name must not resolve outside the system's own folder.
	var escaped := RommCacheManifest.local_path("nes", "../../etc/passwd")
	_ok(escaped.is_empty() or escaped.begins_with(root.path_join("nes")),
		"cache/no traversal out of the system dir", escaped)

	# The manifest keeps its entries and both indexes in process-wide statics, so
	# a background scan that wants to READ it must not go through load_manifest.
	# StorageCleanup.scan() runs on a worker thread; if its manifest read still
	# published into those dictionaries it would race protect_file (every
	# power-on) and evict_to_fit (every download), and the losing write empties
	# the cache index — which the player sees as every downloaded ROM vanishing.
	#
	# Asserted with a sentinel written straight into the shared dictionary and
	# never saved. In-memory only for two reasons: the player's real manifest is
	# the only file this class writes, and — more importantly — a sentinel that
	# existed on disk too would survive a reload, so the case could not go red.
	# Because it is unsaved, load_manifest() would wipe it, which is exactly the
	# signal. Point rom_ids_on_disk back at load_manifest and this fails.
	var live := RommCacheManifest.new()
	live.load_manifest()
	var sentinel := RommCacheManifest.make_key("__romm_selftest_sys", "Sentinel.nes")
	live._entries[sentinel] = {
		"rom_id": 424242, "systemid": "__romm_selftest_sys", "fs_name": "Sentinel.nes",
		"launch": "Sentinel.nes", "members": [], "size": 0, "md5": "",
		"downloaded_at": "", "last_used_at": 0.0,
	}
	_ok(live._entries.has(sentinel), "cache/the sentinel is in the shared view")

	var off_disk := RommCacheManifest.rom_ids_on_disk("__romm_selftest_sys")
	_ok(live._entries.has(sentinel),
		"cache/an on-disk read leaves the shared entries alone", "the read replaced the live manifest")
	_ok(not off_disk.has(424242), "cache/and reports only what is on disk", str(off_disk))

	live._entries.erase(sentinel)
	_ok(not live._entries.has(sentinel), "cache/sentinel cleaned up without touching the file")


# ---------------------------------------------------------------------------
# RomLibrary.scan_roms — the disk walk. Uses a scratch system folder under the
# real roms root, because the path is derived from the systemid and cannot be
# pointed elsewhere. Removed at both ends, so a crashed run leaves nothing.
# ---------------------------------------------------------------------------

func _test_scan_roms() -> void:
	var dir_path := RomLibrary.rom_dir_for_system(TEST_SYSTEM)
	_rm_rf(dir_path)
	DirAccess.make_dir_recursive_absolute(dir_path)

	for f: String in [
		"Game.z64",            # plain
		"UPPER.Z64",           # extension case must not matter
		".hidden.z64",         # dotfile, skipped
		"Disc.bin", "Disc.cue",  # .bin hidden by its .cue descriptor
		"Loose.bin",           # .bin with no .cue survives
		"notes.txt",           # filtered out when an extension list is given
	]:
		var h := FileAccess.open(dir_path.path_join(f), FileAccess.WRITE)
		if h:
			h.store_string("x")
			h.close()
	# A ROM one level down must NOT be found: the scan is flat for every system
	# except the folder_content ones.
	DirAccess.make_dir_recursive_absolute(dir_path.path_join("Sub"))
	var sh := FileAccess.open(dir_path.path_join("Sub").path_join("Nested.z64"), FileAccess.WRITE)
	if sh:
		sh.store_string("x")
		sh.close()

	var exts: Array[String] = ["z64", "cue", "bin"]
	var names: Array[String] = []
	for r: Dictionary in RomLibrary.scan_roms(TEST_SYSTEM, exts):
		names.append(str(r["path"]).get_file())

	_ok("Game.z64" in names, "scan/finds a plain rom", str(names))
	_ok("UPPER.Z64" in names, "scan/extension case insensitive", str(names))
	_ok(not (".hidden.z64" in names), "scan/skips dotfiles", str(names))
	_ok(not ("Disc.bin" in names), "scan/cue hides its bin", str(names))
	_ok("Disc.cue" in names, "scan/keeps the cue", str(names))
	_ok("Loose.bin" in names, "scan/keeps an unpaired bin", str(names))
	_ok(not ("Nested.z64" in names), "scan/is not recursive", str(names))

	# Empty list means "no filter" — this is the call the menu actually makes,
	# and it is why gamelist.json once listed itself as a ROM.
	var unfiltered: Array[String] = []
	for r: Dictionary in RomLibrary.scan_roms(TEST_SYSTEM, [] as Array[String]):
		unfiltered.append(str(r["path"]).get_file())
	_ok("notes.txt" in unfiltered, "scan/empty filter keeps everything", str(unfiltered))

	_rm_rf(dir_path)
	_ok(not DirAccess.dir_exists_absolute(dir_path), "scan/cleaned up")


## The stem index behind every local row. Pure, so it needs no directory.
##
## The tier-1 case shipped: a Satellaview shell sat in its folder as BS-X.sfc
## with a BS-X.srm battery save beside it, the save took the shared stem, and
## because .srm is not a ROM extension the row was then dropped — the game was
## absent from the library with nothing to say why. An imported library arrives
## exactly like that, saves alongside games.
func _test_index_by_basename() -> void:
	var exts: Array[String] = ["sfc", "bs", "z64", "cue", "bin"]

	# Order reversed against the fix: the save comes last, so last-one-wins would
	# hand it the key.
	var rows: Array[Dictionary] = [
		{"path": "/roms/satellaview/BS-X.sfc", "label": "BS-X"},
		{"path": "/roms/satellaview/BS-X.srm", "label": "BS-X"},
	]
	var idx := RomLibrary.index_by_basename(rows, exts)
	_eq(str((idx.get("bs-x", {}) as Dictionary).get("path", "")),
		"/roms/satellaview/BS-X.sfc", "stem/a save does not shadow its game")

	# ...and the same when the game is scanned second.
	rows = [
		{"path": "/roms/satellaview/BS-X.srm", "label": "BS-X"},
		{"path": "/roms/satellaview/BS-X.sfc", "label": "BS-X"},
	]
	idx = RomLibrary.index_by_basename(rows, exts)
	_eq(str((idx.get("bs-x", {}) as Dictionary).get("path", "")),
		"/roms/satellaview/BS-X.sfc", "stem/order does not decide it")

	# A savestate is the other sidecar that lands beside a game.
	rows = [
		{"path": "/roms/n64/Game.state", "label": "Game"},
		{"path": "/roms/n64/Game.z64", "label": "Game"},
	]
	idx = RomLibrary.index_by_basename(rows, exts)
	_eq(str((idx.get("game", {}) as Dictionary).get("path", "")),
		"/roms/n64/Game.z64", "stem/a savestate does not shadow its game")

	# The rule that was already there and must survive: the descriptor wins over
	# the raw track, whichever order they arrive in.
	rows = [
		{"path": "/roms/psx/Disc.cue", "label": "Disc"},
		{"path": "/roms/psx/Disc.bin", "label": "Disc"},
	]
	idx = RomLibrary.index_by_basename(rows, exts)
	_eq(str((idx.get("disc", {}) as Dictionary).get("path", "")),
		"/roms/psx/Disc.cue", "stem/manifest still beats its track")

	# A downloaded .zip is not in any core's list, and until it is unpacked it is
	# still the only thing standing for that game — it must keep the key.
	rows = [{"path": "/roms/n64/Zipped.zip", "label": "Zipped"}]
	idx = RomLibrary.index_by_basename(rows, exts)
	_eq(str((idx.get("zipped", {}) as Dictionary).get("path", "")),
		"/roms/n64/Zipped.zip", "stem/an unpacked-yet .zip still holds its key")

	# Two files that are both real games: either may win, but one must, and the
	# key must not be lost.
	rows = [
		{"path": "/roms/snes/Twin.sfc", "label": "Twin"},
		{"path": "/roms/snes/Twin.bs", "label": "Twin"},
	]
	idx = RomLibrary.index_by_basename(rows, exts)
	_ok(not str((idx.get("twin", {}) as Dictionary).get("path", "")).is_empty(),
		"stem/two real games still yield a row")

	_eq(idx.size(), 1, "stem/a shared stem collapses to one row")


## The server-side twin of the stem rule. A RomM library scanned out of a front
## end's folder lists every save and savestate as a ROM, and each one's name
## matched the downloaded game's file: Banjo-Tooie (USA) showed five times, all
## five rows pointing at one .z64.
func _test_saves_beside_games() -> void:
	var bases := PackedStringArray([
		"banjo-tooie (usa)", "banjo-tooie (usa)", "banjo-tooie (usa)",
		"banjo-tooie (usa)", "banjo-tooie (usa)",
		"kazooie (usa) (rev a).state", "kazooie (usa) (rev a)",
		"lonely (usa)",
		"zipped (usa)", "zipped (usa)",
		"disc (usa)", "disc (usa)"])
	var exts := PackedStringArray([
		"srm", "state", "z64", "state1", "state2",
		"auto", "z64",
		"srm",
		"srm", "zip",
		"cue", "bin"])
	var flags := RommCatalog.compute_hidden_flags(bases, exts)
	_eq(flags[2], 0, "saves/the game keeps its row")
	_eq([flags[0], flags[1], flags[3], flags[4]], [1, 1, 1, 1],
		"saves/its .srm and savestates do not")
	_eq(flags[5], 1, "saves/a .state.auto pairs with its game past the .state in its stem")
	_eq(flags[7], 0, "saves/a save with no game of its name stays visible")
	_eq([flags[8], flags[9]], [1, 0], "saves/a .zip game hides its save and keeps its row")
	_eq([flags[10], flags[11]], [0, 0], "saves/a disc's cue and track are not saves")
	_eq(RommCatalog.count_shown(bases, exts), 6, "saves/the tile count agrees with the list")


## An arcade game's CHD is a folder RomM lists beside the board's zip. The list shows ONE row, the
## zip's; the folder rides along with it (ArcadeDiscs).
func _test_arcade_disc_folders() -> void:
	var bases := PackedStringArray(["thisgame", "thisgame", "plain", "orphan", "other", "other"])
	var exts := PackedStringArray(["", "zip", "zip", "", "zip", ""])
	var flags := RommCatalog.compute_hidden_flags(bases, exts, true)
	_eq(flags[0], 1, "disc/the folder beside its zip is hidden")
	_eq(flags[1], 0, "disc/and the zip keeps its row")
	_eq(flags[2], 0, "disc/a zip with no folder is a plain board")
	_eq(flags[3], 0, "disc/a folder with no zip beside it stays visible")
	_eq([flags[4], flags[5]], [0, 1], "disc/the pairing is by name wherever the rows sit")
	var off := RommCatalog.compute_hidden_flags(bases, exts)
	_eq(off[0], 0, "disc/on any other platform a folder is a game of its own")
	_eq(RommCatalog.count_shown(bases, exts, true), 4, "disc/the tile count agrees with the list")
	_eq(RommCatalog.count_shown(bases, exts), 6, "disc/and counts every row elsewhere")
	var pairs := ArcadeDiscs.pair_folders(bases, exts)
	_eq([pairs[1], pairs[2], pairs[4]], [0, -1, 5], "disc/a board row names its folder's row")
	_ok(ArcadeDiscs.server_holds_disc({"fs_size_bytes": 1455804311}), "disc/a folder with files in it is a disc")
	_ok(not ArcadeDiscs.server_holds_disc({"fs_size_bytes": 0, "multi": false}),
		"disc/a folder RomM lists with no files in it is not (azumanga: 'No files found for ROM')")
	_ok(ArcadeDiscs.applies("mame") and ArcadeDiscs.applies("arcade") and not ArcadeDiscs.applies("psx"),
		"disc/only the arcade family pairs (a legacy id reads as arcade)")


## The worker, end to end against a scripted server that answers only the file list: with the folder
## whole on disk it finishes at once and never asks for the content (the server would have no second
## answer, and the .download file would appear).
func _test_disc_folder_not_fetched_again() -> void:
	const SID := "__disc_again_selftest"
	var root := RommCacheManifest.local_path(SID, "azumanga")
	DirAccess.make_dir_recursive_absolute(root)
	var chd := root.path_join("gdl-0018.chd")
	var h := FileAccess.open(chd, FileAccess.WRITE)
	h.store_buffer(PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8]))
	h.close()
	var body := '{"id": 7, "files": [{"file_name": "gdl-0018.chd", "file_path": "roms/arcade/azumanga", "file_size_bytes": 8}]}'.to_utf8_buffer()
	var head := ("HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: %d\r\n\r\n"
		% body.size()).to_utf8_buffer()
	var srv := FakeServer.new()
	if not srv.start([[0, head + body]]):
		_ok(false, "again/could not listen")
		return
	var dl := RommDownloader.new()
	var done := {"n": 0, "ok": false, "path": ""}
	dl.download_finished.connect(func(_id: int, ok: bool, path: String, _err: String) -> void:
		done["n"] = int(done["n"]) + 1
		done["ok"] = ok
		done["path"] = path)
	var args := {"entry": {"id": 7, "fs_name": "azumanga", "multi": false, "md5_hash": ""}, "systemid": SID,
		"base_url": "http://127.0.0.1:%d" % srv.port, "headers": PackedStringArray(), "folder": true,
		"archive_extractor": null}
	var t := Thread.new()
	t.start(func() -> void: dl._worker(args))
	var deadline := Time.get_ticks_msec() + 15000
	while t.is_alive() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	t.wait_to_finish()
	for i in 3:
		await get_tree().process_frame
	srv.stop()
	var asked := _printable(srv.received)
	_eq(int(done["n"]), 1, "again/it finishes once")
	_ok(bool(done["ok"]) and str(done["path"]) == chd, "again/with the CHD already there as the result (%s)" % done["path"])
	_ok(asked.contains("GET /api/roms/7 ") and not asked.contains("/content/"),
		"again/having asked only for the file list, never the content")
	_ok(not FileAccess.file_exists(RommCacheManifest.local_path(SID, "azumanga.download.part")),
		"again/and no download was started")
	dl.free()
	DirAccess.remove_absolute(chd)
	DirAccess.remove_absolute(root)
	DirAccess.remove_absolute(root.get_base_dir())


## A disc folder already on disk is not fetched again: the server's file list is compared with what is
## under <folder>/ by name and size.
## An arcade library in an ALIAS folder (fba, cps2, stv...) counts a game with a disc once: the index writer asks the platform, not the folder's name,
## whether a row can be a disc folder. It asked the name, and every aliased arcade library's badge counted each disc folder as a game.
func _test_disc_count_under_alias() -> void:
	var dir := "user://romm_tests_alias/fba/.romm"
	_rm_rf("user://romm_tests_alias")
	DirAccess.make_dir_recursive_absolute(dir)
	var lines := {}
	lines[1] = JSON.stringify({"id": 1, "name": "This Game", "sort_name": "this game", "fs_name": "thisgame.zip", "regions": []})
	lines[2] = JSON.stringify({"id": 2, "name": "thisgame", "sort_name": "thisgame", "fs_name": "thisgame", "regions": []})
	var written := RommCatalog._write_index(dir, RommCatalog._rows_from_lines(lines), "arcade")
	_eq(int(written["shown"]), 1, "disc/an arcade library in an alias folder counts the board, not its disc folder")
	_rm_rf("user://romm_tests_alias")


func _test_disc_folder_on_disk() -> void:
	const SID := "__disc_held_selftest"
	var records := [
		{"file_name": "gdl-0018.chd", "file_path": "roms/arcade/azumanga", "file_size_bytes": 8},
		{"file_name": "extra.bin", "file_path": "roms/arcade/azumanga/sub", "file_size_bytes": 3},
		{"file_name": "../evil", "file_path": "roms/arcade/azumanga", "file_size_bytes": 1}]
	var files := RommDownloader.folder_files_of(records, "azumanga")
	_eq(files.map(func(f: Dictionary) -> String: return str(f["relative"])), ["gdl-0018.chd", "sub/extra.bin"],
		"held/the file list reads each file's place under the folder, and drops an unsafe name")
	_eq(RommDownloader.folder_files_of("not a list", "azumanga"), [], "held/nothing known is no files")

	var root := RommCacheManifest.local_path(SID, "azumanga")
	DirAccess.make_dir_recursive_absolute(root.path_join("sub"))
	var chd := root.path_join("gdl-0018.chd")
	var extra := root.path_join("sub/extra.bin")
	var h := FileAccess.open(chd, FileAccess.WRITE)
	h.store_buffer(PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8]))
	h.close()
	_eq(RommDownloader.disc_folder_on_disk(files, SID, "azumanga")["complete"], false,
		"held/a file of the folder missing is not complete")
	h = FileAccess.open(extra, FileAccess.WRITE)
	h.store_buffer(PackedByteArray([1, 2, 3]))
	h.close()
	var held := RommDownloader.disc_folder_on_disk(files, SID, "azumanga")
	_ok(bool(held["complete"]), "held/every file there at the server's size is complete")
	_eq(str(held["launch"]), chd, "held/and it launches the CHD, not the first file listed")
	_eq((held["members"] as Array).map(func(m: Dictionary) -> String: return str(m["path"])),
		["azumanga/gdl-0018.chd", "azumanga/sub/extra.bin"], "held/its members are named from the roms root")
	h = FileAccess.open(chd, FileAccess.WRITE)
	h.store_buffer(PackedByteArray([1, 2, 3]))
	h.close()
	_eq(RommDownloader.disc_folder_on_disk(files, SID, "azumanga")["complete"], false,
		"held/a file of another size is fetched again")
	_eq(RommDownloader.disc_folder_on_disk([], SID, "azumanga")["complete"], false,
		"held/a server that gave no files is not trusted to say it is all there")
	DirAccess.remove_absolute(chd)
	DirAccess.remove_absolute(extra)
	DirAccess.remove_absolute(root.path_join("sub"))
	DirAccess.remove_absolute(root)
	DirAccess.remove_absolute(root.get_base_dir())


## RomM serves a folder that holds ONE file as that file (`has_nested_single_file`), not as a zip: the
## downloader asks which file it is and puts it at <folder>/<its name>. A scripted server answers the
## one question; the stand-in system keeps the player's real roms folders out of it.
func _test_disc_folder_single_file() -> void:
	const SID := "__disc_selftest"
	var body := '{"id": 7, "files": [{"file_name": "gdl-0018.chd"}]}'.to_utf8_buffer()
	var head := ("HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: %d\r\n\r\n"
		% body.size()).to_utf8_buffer()
	var downloaded := RommCacheManifest.local_path(SID, "azumanga.download")
	DirAccess.make_dir_recursive_absolute(downloaded.get_base_dir())
	# What an earlier build left: the disc saved as a plain file called azumanga, in the way of the folder.
	var stray := RommCacheManifest.local_path(SID, "azumanga")
	var sf := FileAccess.open(stray, FileAccess.WRITE)
	sf.store_buffer("MComprHD".to_utf8_buffer())
	sf.close()
	var f := FileAccess.open(downloaded, FileAccess.WRITE)
	f.store_buffer("MComprHD".to_utf8_buffer())
	f.close()
	var dl := RommDownloader.new()
	var srv := FakeServer.new()
	if not srv.start([[0, head + body]]):
		_ok(false, "disc/could not listen")
		return
	var box := {"out": {"error": "no answer"}}
	var args := {"base_url": "http://127.0.0.1:%d" % srv.port, "headers": PackedStringArray()}
	var t := Thread.new()
	t.start(func() -> void: box["out"] = dl._place_single_file(args, downloaded, SID, "azumanga", 7))
	var deadline := Time.get_ticks_msec() + 15000
	while t.is_alive() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	srv.stop()
	t.wait_to_finish()
	var got := {"out": box["out"]}
	var out: Dictionary = got["out"]
	var target := RommCacheManifest.local_path(SID, "azumanga/gdl-0018.chd")
	_eq(str(out.get("error", "x")), "", "disc/a one-file folder is placed without an error")
	_eq(str(out.get("relative", "")), "azumanga/gdl-0018.chd", "disc/under the folder of its name, by its own name")
	_ok(FileAccess.file_exists(target), "disc/the file is there")
	_ok(not FileAccess.file_exists(downloaded), "disc/and the download under its temporary name is gone")
	_ok(DirAccess.dir_exists_absolute(RommCacheManifest.local_path(SID, "azumanga")),
		"disc/azumanga is a folder now, the stray file an earlier build left is gone")
	dl.free()
	DirAccess.remove_absolute(target)
	DirAccess.remove_absolute(target.get_base_dir())
	DirAccess.remove_absolute(downloaded.get_base_dir())
	_ok(RommDownloader.is_disc_folder({"fs_name": "azumanga"}, "arcade"), "disc/a no-extension name on arcade is a disc folder")
	_ok(not RommDownloader.is_disc_folder({"fs_name": "azumanga.zip"}, "arcade"), "disc/a zip is not")
	_ok(not RommDownloader.is_disc_folder({"fs_name": "azumanga"}, "psx"), "disc/nor is a folder on another system")
	# The list the on-disk check already had is used, not asked for again: with the server gone by then, the finished download is still placed
	# (a second request that failed threw it away with "RomM did not name the disc file").
	var again := RommCacheManifest.local_path(SID, "kgame.download")
	DirAccess.make_dir_recursive_absolute(again.get_base_dir())
	var g := FileAccess.open(again, FileAccess.WRITE)
	g.store_buffer("MComprHD".to_utf8_buffer())
	g.close()
	var dl2 := RommDownloader.new()
	var gone_server := {"base_url": "http://127.0.0.1:9", "headers": PackedStringArray()}
	var placed := dl2._place_single_file(gone_server, again, SID, "kgame", 8, [{"name": "k.chd", "size": 8, "relative": "k.chd"}])
	var k_target := RommCacheManifest.local_path(SID, "kgame/k.chd")
	_ok(str(placed.get("error", "x")) == "" and FileAccess.file_exists(k_target),
		"disc/a one-file folder is placed from the list already asked for, with the server gone (%s)" % str(placed.get("error", "")))
	dl2.free()
	DirAccess.remove_absolute(k_target)
	DirAccess.remove_absolute(k_target.get_base_dir())
	DirAccess.remove_absolute(again)
	DirAccess.remove_absolute(again.get_base_dir())


## The disc folder unpacks INTO a folder of its name, whether or not RomM's archive carries one.
func _test_archive_plan_prefix() -> void:
	var path := OS.get_cache_dir().path_join("romm_prefix_test.zip")
	var packer := ZIPPacker.new()
	if packer.open(path) != OK:
		_ok(false, "prefix/could not write the test archive")
		return
	for entry: String in ["flat.chd", "thisgame/nested.chd"]:
		packer.start_file(entry)
		packer.write_file("x".to_utf8_buffer())
		packer.close_file()
	packer.close()
	var reader := ZIPReader.new()
	reader.open(path)
	var root := OS.get_cache_dir().path_join("romm_prefix_root")
	var plain := RommDownloader._archive_plan(reader, root)
	var folded := RommDownloader._archive_plan(reader, root, "thisgame")
	reader.close()
	DirAccess.remove_absolute(path)
	var plain_rel: Array = plain.map(func(p: Dictionary) -> String: return str(p["relative"]))
	var folded_rel: Array = folded.map(func(p: Dictionary) -> String: return str(p["relative"]))
	_eq(plain_rel, ["flat.chd", "thisgame/nested.chd"], "prefix/no prefix leaves the layout alone")
	_eq(folded_rel, ["thisgame/flat.chd", "thisgame/nested.chd"],
		"prefix/a flat archive goes under the folder and a nested one is not nested twice")


## The flag on a ROM row and in the variants list. The region values are the
## ones RomM and the gamelists hold on the library this was written against.
func _test_region_flags() -> void:
	_eq(MenuIcons.region_flag("USA"), String.chr(0x1F1FA) + String.chr(0x1F1F8),
		"flags/USA is the US flag")
	_eq(MenuIcons.region_flag("us"), MenuIcons.region_flag("USA"),
		"flags/a region code draws the same flag as its name")
	_eq(MenuIcons.region_flag(" Europe "), MenuIcons.region_flag("eu"),
		"flags/case and padding do not matter")
	for r: String in ["Unknown", "Unlicensed", "Public Domain", ""]:
		_eq(MenuIcons.region_flag(r), "", "flags/'%s' has no flag" % r)
	_eq(MenuIcons.region_flags(PackedStringArray(["USA", "us", "Europe"])),
		MenuIcons.region_flag("USA") + MenuIcons.region_flag("Europe"),
		"flags/a region named twice draws once")

	var held := ["Japan", "Europe", "USA", "Germany", "France", "Italy", "Spain",
		"Asia", "jp", "Korea", "Australia", "World", "Netherlands", "Taiwan",
		"Russia", "England", "Brazil", "Sweden", "us", "China", "Finland", "Canada",
		"Norway", "eu", "kr", "Greece", "br", "Hong Kong", "cn"]
	var unmapped := held.filter(func(r: String) -> bool: return MenuIcons.region_flag(r).is_empty())
	_eq(unmapped, [], "flags/every country region the library holds has a flag")

	# A flag the subset lacks still draws: as two letter boxes, or a system
	# font's glyph.
	var font := MenuIcons.flags_font()
	_ok(font != null, "flags/the flag font loads")
	if font == null:
		return
	var ts := TextServerManager.get_primary_interface()
	var wrong: Array = []
	for key: String in MenuIcons.REGION_FLAGS.keys() + MenuIcons.REGION_GLYPHS.keys():
		var line := TextLine.new()
		line.add_string(MenuIcons.region_flag(key), font, 32)
		var glyphs: Array = ts.shaped_text_get_glyphs(line.get_rid())
		if glyphs.size() != 1 or not font.get_rids().has(glyphs[0]["font_rid"]) \
				or int(glyphs[0]["index"]) == 0:
			wrong.append(key)
	_eq(wrong, [], "flags/every flag shapes to one glyph of the bundled font")

	# A region filter option is "<flag> <name>" in whatever font the dropdown was
	# handed, so both symbol chains have to reach the flag font.
	var chains := {"symbols()": MenuIcons.symbols(),
		"with_symbols()": MenuIcons.with_symbols(ThemeDB.fallback_font)}
	for chain_name: String in chains:
		var option := TextLine.new()
		option.add_string(MenuIcons.region_flag("Brazil") + " Brazil", chains[chain_name], 32)
		var shaped: Array = ts.shaped_text_get_glyphs(option.get_rid())
		var first: Dictionary = shaped[0] if not shaped.is_empty() else {}
		_ok(font.get_rids().has(first.get("font_rid", RID())) and int(first.get("end", 0)) == 2,
			"flags/%s draws a region option's flag from the flag font" % chain_name)


# ---------------------------------------------------------------------------
# Deleting a game — what goes with it, and what must not.
#
# Deleting a ROM used to remove the bytes and nothing else: its library row, its
# box art, its manual and its cached cover all stayed forever, because
# GamelistManager had no removal API at all. These cover the removal rules and
# the one boundary that matters — saves are NEVER swept with a game, since a ROM
# can be downloaded again and a save cannot.
#
# Uses the same scratch system folder as the scan cases, removed at both ends.
# ---------------------------------------------------------------------------

func _test_gamelist_removal() -> void:
	var dir_path := RomLibrary.rom_dir_for_system(TEST_SYSTEM)
	_rm_rf(dir_path)
	DirAccess.make_dir_recursive_absolute(dir_path)
	_touch(dir_path.path_join("Kept.z64"))

	var gl := GamelistManager.new()
	gl.invalidate(TEST_SYSTEM)
	for entry: Array in [["Kept.z64", "keep"], ["Gone.z64", "drop"], ["Also.z64", "drop"]]:
		gl.add_or_merge_rom(TEST_SYSTEM,
			{"game_id": str(entry[1]), "name": str(entry[1])},
			{"path": "./" + str(entry[0]), "romname": str(entry[0])})

	# Absolute or relative, both must resolve to the same row.
	_ok(gl.remove_rom(TEST_SYSTEM, dir_path.path_join("Also.z64")), "del/remove by absolute path")
	_ok(not gl.known_rom_paths(TEST_SYSTEM).has("./Also.z64"), "del/removed row is gone")
	_ok(gl.known_rom_paths(TEST_SYSTEM).has("./Kept.z64"), "del/other rows untouched")
	_ok(not gl.remove_rom(TEST_SYSTEM, "Also.z64"), "del/removing twice is not an error")
	_ok(not gl.remove_rom(TEST_SYSTEM, "Nonesuch.z64"), "del/unknown rom refuses")

	# The "drop" game held two ROMs and one is left, so the game must survive.
	var by_id := {}
	for g: Dictionary in gl.load_gamelist(TEST_SYSTEM).get("games", []):
		by_id[str(g.get("game_id", ""))] = g
	_ok(by_id.has("drop"), "del/game survives while a rom remains")
	_eq((by_id["drop"] as Dictionary).get("roms", []).size(), 1, "del/last rom standing")

	# Removing the last one takes the game with it: an entry the library claims
	# and cannot produce is exactly the stale row this exists to stop.
	_ok(gl.remove_rom(TEST_SYSTEM, "Gone.z64"), "del/remove the last rom")
	var ids := {}
	for g: Dictionary in gl.load_gamelist(TEST_SYSTEM).get("games", []):
		ids[str(g.get("game_id", ""))] = true
	_ok(not ids.has("drop"), "del/empty game entry removed", str(ids.keys()))

	# prune_missing judges by the file, not by the row.
	gl.add_or_merge_rom(TEST_SYSTEM, {"game_id": "ghost", "name": "ghost"},
		{"path": "./Ghost.z64", "romname": "Ghost.z64"})
	var pruned := gl.prune_missing(TEST_SYSTEM)
	_ok("./Ghost.z64" in pruned, "del/prune drops the missing", str(pruned))
	_ok(gl.known_rom_paths(TEST_SYSTEM).has("./Kept.z64"), "del/prune keeps what is on disk")

	# The preferred flag must not be left on a row that is gone — get_preferred_rom
	# falls back to roms[0], but set_preferred_rom reads the flags, so with none
	# set the answer depends on which reader asks.
	gl.invalidate(TEST_SYSTEM)
	for n: String in ["A.z64", "B.z64"]:
		_touch(dir_path.path_join(n))
		gl.add_or_merge_rom(TEST_SYSTEM, {"game_id": "pref", "name": "pref"},
			{"path": "./" + n, "romname": n})
	_ok(gl.remove_rom(TEST_SYSTEM, "A.z64"), "del/remove the preferred copy")
	for g: Dictionary in gl.load_gamelist(TEST_SYSTEM).get("games", []):
		if str(g.get("game_id", "")) == "pref":
			_ok(bool(GamelistManager.get_preferred_rom(g).get("preferred", false)),
				"del/preferred moves to a surviving rom")

	# The scraper's disc numbers outlive a writer that does not know them (a re-download).
	gl.add_or_merge_rom(TEST_SYSTEM, {"game_id": "discs", "name": "discs", "scraped": true},
		{"path": "./Two (Disc 1).z64", "romname": "Two (Disc 1).z64", "disc_num": 1, "disc_total": 2})
	gl.add_or_merge_rom(TEST_SYSTEM, {"game_id": "discs", "name": "discs"},
		{"path": "./Two (Disc 1).z64", "romname": "Two (Disc 1).z64"})
	for g: Dictionary in gl.load_gamelist(TEST_SYSTEM).get("games", []):
		if str(g.get("game_id", "")) == "discs":
			var kept: Dictionary = (g.get("roms", []) as Array)[0]
			_ok(int(kept.get("disc_total", 0)) == 2 and int(kept.get("disc_num", 0)) == 1,
				"merge/the disc numbers are kept", str(kept))

	_rm_rf(dir_path)


func _test_media_and_cleanup() -> void:
	var dir_path := RomLibrary.rom_dir_for_system(TEST_SYSTEM)
	_rm_rf(dir_path)
	DirAccess.make_dir_recursive_absolute(dir_path)
	_touch(dir_path.path_join("Live.z64"))

	var media := RomMedia.media_root(TEST_SYSTEM)
	for rel: String in ["box/Live.png", "wheel/Live.jpg", "manual/Live.pdf",
						"box/Dead.png", "label/Dead.png", "romm/4242_s.webp"]:
		DirAccess.make_dir_recursive_absolute(media.path_join(rel).get_base_dir())
		_touch(media.path_join(rel))

	# Art is keyed on the ROM's basename and the extension is whatever the
	# scraper was handed, so a composed path would miss the .jpg every time.
	var live := RomMedia.scraped_for_rom(TEST_SYSTEM, "Live.z64")
	_eq(live.size(), 3, "media/finds every extension for one rom")
	_ok(RomMedia.scraped_for_rom(TEST_SYSTEM, "./sub/Live.cue").size() == 3,
		"media/matches a rom-relative path")
	_eq(RomMedia.scraped_for_rom(TEST_SYSTEM, "Nothing.z64").size(),
		0, "media/unknown rom has none")

	# The RomM cover is keyed on the server id instead, and the index has to say
	# so or the sweep cannot tell the two schemes apart.
	var index := RomMedia.index(TEST_SYSTEM)
	_eq(str(index.get(media.path_join("box/Live.png"), "")),
		"Live", "media/index keys scraped art by basename")
	_eq(str(index.get(media.path_join("romm/4242_s.webp"), "")),
		"romm:4242", "media/index keys romm art by id")
	_eq(RomMedia.romm_art_for_id(TEST_SYSTEM, 4242).size(), 1, "media/romm art found by id")
	_eq(RomMedia.romm_art_for_id(TEST_SYSTEM, 1).size(), 0, "media/wrong id finds nothing")

	# A sweep must spare art whose ROM is still here and take the rest.
	var found := StorageCleanup.scan()
	var orphans := {}
	for p: String in (found.get(StorageCleanup.MEDIA, {}) as Dictionary).get("paths", []):
		orphans[p] = true
	var sample := _sample(orphans)
	_ok(not orphans.has(media.path_join("box/Live.png")),
		"cleanup/keeps art for a rom on disk", sample)
	_ok(orphans.has(media.path_join("box/Dead.png")), "cleanup/finds art with no rom", sample)
	# A cover with no download IS found, but under COVERS — asserted just below.
	# What matters here is that it does not ALSO land in the artwork category.
	_ok(not orphans.has(media.path_join("romm/4242_s.webp")),
		"cleanup/a cover is not counted as scraped artwork", sample)

	# A cached RomM cover is not an orphan, it is a cache — its own category, or
	# it dominates the total and a sweep looks like it reclaimed far more than it
	# did. 3,184 of them against 163 scraped files on a real disk.
	var covers := {}
	for p: String in (found.get(StorageCleanup.COVERS, {}) as Dictionary).get("paths", []):
		covers[p] = true
	_ok(covers.has(media.path_join("romm/4242_s.webp")),
		"cleanup/romm cover is its own category", _sample(covers))
	_ok(not covers.has(media.path_join("box/Dead.png")),
		"cleanup/scraped art is not filed as a cover", _sample(covers))

	# THE boundary: the two that cannot be got back by pressing a button are
	# reported but never pre-selected. Saves are progress; a BIOS folder is
	# firmware no server here hands out, and removing a core is routine.
	_ok(not (StorageCleanup.SAVES in StorageCleanup.DEFAULT_SELECTED),
		"cleanup/saves are never swept by default")
	_ok(not (StorageCleanup.CORE_SYSTEM in StorageCleanup.DEFAULT_SELECTED),
		"cleanup/bios folders are never swept by default")
	_ok(StorageCleanup.MEDIA in StorageCleanup.DEFAULT_SELECTED, "cleanup/media is sweepable")

	# purge_rom_metadata takes one ROM's art and leaves its neighbours'.
	var freed := StorageCleanup.purge_rom_metadata(TEST_SYSTEM, "Live.z64", 0)
	_ok(freed >= 0, "cleanup/purge reports bytes")
	_ok(not FileAccess.file_exists(media.path_join("box/Live.png")),
		"cleanup/purge took the box art")
	_ok(not FileAccess.file_exists(media.path_join("manual/Live.pdf")),
		"cleanup/purge took the manual")
	_ok(FileAccess.file_exists(media.path_join("box/Dead.png")),
		"cleanup/purge left another rom's art alone")
	# It is metadata only — the ROM itself is the caller's to remove, and a purge
	# that took the file would delete the game twice over.
	_ok(FileAccess.file_exists(dir_path.path_join("Live.z64")),
		"cleanup/purge does not touch the rom")

	_rm_rf(dir_path)
	_ok(not DirAccess.dir_exists_absolute(dir_path), "cleanup/cleaned up")


## The category gate — the one rule in this feature that must never regress.
##
## Driven against a HAND-BUILT findings dict, never a real scan: calling
## remove() with SAVES on whatever scan() found would delete the developer's own
## orphaned saves the first time this suite ran. The gate is what is under test,
## not the scanner, so the input is synthetic on purpose.
func _test_cleanup_gate() -> void:
	var dir_path := RomLibrary.rom_dir_for_system(TEST_SYSTEM)
	_rm_rf(dir_path)
	var art := RomMedia.media_root(TEST_SYSTEM).path_join("box/Sweepable.png")
	var save_dir := dir_path.path_join("__fake_save")
	_touch(art)
	_touch(save_dir.path_join("game.srm"))

	var found := {
		StorageCleanup.MEDIA: {"label": "m", "count": 1, "bytes": 1, "paths": [art]},
		StorageCleanup.SAVES: {"label": "s", "count": 1, "bytes": 1, "paths": [save_dir]},
	}

	var res := StorageCleanup.remove(found, StorageCleanup.DEFAULT_SELECTED)
	_ok(not FileAccess.file_exists(art), "gate/sweeps the safe category")
	_ok(FileAccess.file_exists(save_dir.path_join("game.srm")),
		"gate/SAVES SURVIVES A DEFAULT SWEEP")
	_eq(int(res["removed"]), 1, "gate/counts only what it removed")

	# Named explicitly, it goes — and a directory goes with its contents.
	StorageCleanup.remove(found, [StorageCleanup.SAVES])
	_ok(not DirAccess.dir_exists_absolute(save_dir), "gate/saves removed when asked for by name")

	# A category present in the findings but absent from `kinds` is untouched,
	# which is what makes the checkboxes mean anything.
	_touch(art)
	StorageCleanup.remove(found, [StorageCleanup.SAVES])
	_ok(FileAccess.file_exists(art), "gate/unnamed category untouched")

	_rm_rf(dir_path)


## Which folder requirements may be offered BIOS files from the server.
##
## Both PS2 cores declare two directories, and only one of them is for BIOS.
## Keying the picker on the systemid alone offered the same 68 PS2 dumps for
## `pcsx2/resources` — a shaders/GameIndex/fonts folder — and pressing Get all
## there filed twenty of them in the wrong place on a real headset.
func _test_bios_folder_rule() -> void:
	var V: Callable = SpawnMenuCoresView._is_bios_folder

	_ok(V.call("pcsx2/bios"), "biosdir/pcsx2 bios is one")
	_ok(V.call("pcsx2/bios/"), "biosdir/trailing slash still one")
	_ok(V.call("bios"), "biosdir/a bare bios folder is one")
	_ok(V.call("PCSX2/BIOS"), "biosdir/case does not matter")

	# The three shapes in the info database that are NOT bios folders.
	_ok(not V.call("pcsx2/resources"), "biosdir/pcsx2 resources is not")
	_ok(not V.call("mkxp-z/RTP/Standard"), "biosdir/mkxp RTP is not")
	_ok(not V.call("mkxp-z/RTP/RPGVXAce"), "biosdir/mkxp RTP VXAce is not")
	_ok(not V.call(""), "biosdir/empty is not")

	# Every directory requirement the shipped .info files actually declare, so a
	# new core with a new folder shape shows up here rather than in a bug report.
	var dirs: Dictionary = {}
	var db := CoreInfoDatabase.shared()
	for core: String in ["pcsx2", "pcee2", "yaps2", "mkxp-z"]:
		for req: Dictionary in FirmwareRequirements.from_info(db.get_by_core_name(core)):
			if bool(req.get("is_dir", false)):
				dirs[str(req["path"])] = true
	_ok(dirs.has("pcsx2/bios") and dirs.has("pcsx2/resources"),
		"biosdir/corpus still only these folders", str(dirs.keys()))
	var offered: Array = []
	for d: String in dirs:
		if V.call(d):
			offered.append(d)
	_eq(offered, ["pcsx2/bios"], "biosdir/exactly one folder shape takes server files")


## Which directories under system/ may be offered for deletion.
##
## Both shapes below were live on a real disk and both were pre-ticked before the
## gate went in: `cheats/` is shared infrastructure holding dolphin-emu/*.cht,
## and `melonDS DS/` belongs to a core that IS installed but names its directory
## after its display name rather than its core_name. "Not installed" was the
## wrong test; "is a core this app knows about, and is not installed" is right,
## because it leaves anything unidentifiable alone.
func _test_cleanup_core_dirs() -> void:
	var system_root := CoreDownloadManager.default_core_root().path_join("system")
	var db := CoreInfoDatabase.shared()

	# The gate itself, asserted directly — the scan cannot be pointed at a
	# scratch libretro root, so planting directories under the real one to prove
	# it would risk the developer's own firmware.
	_ok(db.get_by_core_name("cheats").is_empty(), "coredir/cheats is not a core name")
	_ok(db.get_by_core_name("melonDS DS").is_empty(), "coredir/a display name is not a core name")
	_ok(not db.get_by_core_name("melondsds").is_empty(),
		"coredir/the core behind that display name IS known")
	_ok(not db.get_by_core_name("snes9x").is_empty(), "coredir/a real core name is known")

	# And the live scan: nothing it offers may be a directory the database
	# cannot name, whatever is actually on this machine.
	var offered := (StorageCleanup.scan().get(StorageCleanup.CORE_SYSTEM, {}) as Dictionary)
	var bad := {}
	for p: String in offered.get("paths", []):
		var leaf := str(p).trim_suffix("/").get_file()
		if db.get_by_core_name(leaf).is_empty():
			bad[p] = true
	_eq(bad.size(), 0, "coredir/offers no unidentifiable directory")
	# Belt and braces: name the two that actually shipped wrong.
	for leaf: String in ["cheats", "melonDS DS"]:
		_ok(not (system_root.path_join(leaf) in offered.get("paths", [])),
			"coredir/never offers %s" % leaf)


## A "folder as file" game — a directory named Game.cue holding the cue and its
## tracks, the layout ES-DE and RetroDECK use. The folder IS the ROM, so its art
## must not be swept.
func _test_cleanup_folder_as_file() -> void:
	var dir_path := RomLibrary.rom_dir_for_system(TEST_SYSTEM)
	_rm_rf(dir_path)
	# The common shape: the folder and its launch file share a name.
	_touch(dir_path.path_join("Disc Game.cue/Disc Game.cue"))
	_touch(dir_path.path_join("Disc Game.cue/Disc Game.bin"))
	# And the shape that actually tests the rule: a folder whose contents are
	# named nothing like it, so ONLY the folder's own name can vouch for the art.
	# Without it, the two cases above pass whether or not folders are recorded.
	_touch(dir_path.path_join("Compilation.m3u/track01.bin"))
	_touch(dir_path.path_join("Compilation.m3u/track02.bin"))

	var media := RomMedia.media_root(TEST_SYSTEM)
	_touch(media.path_join("box/Disc Game.png"))
	_touch(media.path_join("box/Compilation.png"))
	_touch(media.path_join("box/Vanished.png"))
	# Art keyed on a file INSIDE the folder must survive too — the walk records
	# the folder's own name and its contents.
	_touch(media.path_join("label/Disc Game.png"))

	var orphans := {}
	for p: String in (StorageCleanup.scan().get(StorageCleanup.MEDIA, {}) as Dictionary
			).get("paths", []):
		orphans[p] = true
	# The sweep sees the whole real library, so a failure would otherwise print
	# every orphan on the disk — hundreds of lines nobody reads.
	var sample := _sample(orphans)

	_ok(not orphans.has(media.path_join("box/Disc Game.png")),
		"folder/keeps art for a folder-as-file game", sample)
	_ok(not orphans.has(media.path_join("box/Compilation.png")),
		"folder/keeps art when only the folder name matches", sample)
	_ok(not orphans.has(media.path_join("label/Disc Game.png")),
		"folder/keeps art keyed on a member", sample)
	_ok(orphans.has(media.path_join("box/Vanished.png")),
		"folder/still finds a real orphan beside it", sample)

	_rm_rf(dir_path)


## A gamelist row whose path escapes the ROM root resolves to nothing. It must
## read as missing and be pruned, not silently kept forever because the check
## could not answer.
func _test_gamelist_bad_paths() -> void:
	var dir_path := RomLibrary.rom_dir_for_system(TEST_SYSTEM)
	_rm_rf(dir_path)
	DirAccess.make_dir_recursive_absolute(dir_path)
	_touch(dir_path.path_join("Real.z64"))

	var gl := GamelistManager.new()
	gl.invalidate(TEST_SYSTEM)
	for bad: String in ["./../../etc/passwd", "./", "C:/Windows/system.ini"]:
		gl.add_or_merge_rom(TEST_SYSTEM, {"game_id": bad, "name": bad},
			{"path": bad, "romname": bad})
	gl.add_or_merge_rom(TEST_SYSTEM, {"game_id": "ok", "name": "ok"},
		{"path": "./Real.z64", "romname": "Real.z64"})

	var pruned := gl.prune_missing(TEST_SYSTEM)
	_ok("./../../etc/passwd" in pruned, "badpath/traversal pruned", str(pruned))
	_ok("C:/Windows/system.ini" in pruned, "badpath/absolute pruned", str(pruned))
	_ok(gl.known_rom_paths(TEST_SYSTEM).has("./Real.z64"), "badpath/real rom kept")

	_rm_rf(dir_path)


## Uninstalling a core. Runs against the real cores directory because the path is
## derived, not injectable — under a name nothing could ever ship as, and the
## cores manifest is byte-restored afterwards: rewriting it round-trips through
## JSON, and the user's real install is not this suite's to reformat.
func _test_core_uninstall() -> void:
	const FAKE := "__cleanup_selftest"
	var cores_dir := CoreDownloadManager.default_cores_dir()
	var manifest_path := CoreDownloadManager.default_manifest_dir().path_join(
		"cores_manifest.json")

	var backup := ""
	var had_manifest := FileAccess.file_exists(manifest_path)
	if had_manifest:
		backup = FileAccess.get_file_as_string(manifest_path)

	# The naming rules, driven with an explicit suffix list rather than this
	# platform's. Desktop has ONE suffix, so a test that leaned on the live list
	# could not tell "removes every variant" from "removes the only one" — it
	# passed with the loop cut down to a single name.
	var android := PackedStringArray(["_libretro_android", "_libretro"])
	var both := CoreDownloadManager.core_lib_filenames(FAKE, android, ".so")
	_eq(both.size(), 2, "uninstall/android has two naming variants")
	_eq(both[0], FAKE + "_libretro_android.so", "uninstall/canonical variant first")
	_eq(CoreDownloadManager.core_name_from_lib_filename(
			FAKE + "_libretro_android.so", android, ".so"),
		FAKE, "uninstall/round-trips the android name")
	_eq(CoreDownloadManager.core_name_from_lib_filename(
			FAKE + "_libretro.so", android, ".so"),
		FAKE, "uninstall/round-trips the bare name")
	_eq(CoreDownloadManager.core_name_from_lib_filename("readme.txt", android, ".so"),
		"", "uninstall/a non-core filename yields nothing")

	var names := CoreDownloadManager.core_lib_filenames(FAKE)
	_ok(names.size() > 0, "uninstall/has a filename for this platform")
	for n: String in names:
		_touch(cores_dir.path_join(n))
	# A stray file under a name uninstall must NOT touch, to prove the sweep is
	# scoped to this core rather than to anything sharing its prefix.
	var bystander := cores_dir.path_join(FAKE + "2" + names[0].trim_prefix(FAKE))
	_touch(bystander)

	var res := CoreDownloadManager.uninstall(FAKE)
	_ok(bool(res["ok"]), "uninstall/reports ok", str(res))
	var left := 0
	for n: String in names:
		if FileAccess.file_exists(cores_dir.path_join(n)):
			left += 1
	_eq(left, 0, "uninstall/removes this platform's library")
	_ok(FileAccess.file_exists(bystander), "uninstall/leaves a similarly named core alone")
	DirAccess.remove_absolute(bystander)

	# Uninstalling what is not there must fail rather than report success — the
	# UI turns ok into "Removed X, N freed".
	var again := CoreDownloadManager.uninstall(FAKE)
	_ok(not bool(again["ok"]), "uninstall/absent core refuses", str(again))
	_ok(not str(again["error"]).is_empty(), "uninstall/absent core says why")
	_ok(not bool(CoreDownloadManager.uninstall("")["ok"]), "uninstall/empty name refuses")

	# Nothing in the scene, so nothing can be using it.
	_eq(CoreDownloadManager.systems_using(FAKE).size(),
		0, "uninstall/nothing is using a fake core")
	_eq(CoreDownloadManager.systems_using("").size(),
		0, "uninstall/an unnamed core is used by nothing")

	if had_manifest:
		var f := FileAccess.open(manifest_path, FileAccess.WRITE)
		if f:
			f.store_string(backup)
			f.close()
	elif FileAccess.file_exists(manifest_path):
		DirAccess.remove_absolute(manifest_path)
	_ok(not had_manifest or FileAccess.get_file_as_string(manifest_path) == backup,
		"uninstall/manifest restored")


## A readable slice of a set that may legitimately hold thousands of entries.
func _sample(found: Dictionary, limit: int = 6) -> String:
	var keys := found.keys()
	var head: Array = keys.slice(0, mini(limit, keys.size()))
	return "%d found, e.g. %s" % [keys.size(), str(head)]


func _touch(path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string("x")
		f.close()


# ---------------------------------------------------------------------------
# RommHttp — what a stalled server does to the thread waiting on it.
#
# A RomM box that accepts the connection and then goes quiet froze the whole app:
# the body loop had no deadline, so the worker sat on the socket indefinitely and
# whoever joined that thread sat there with it. These drive a real socket that
# behaves exactly that way, on loopback, with no RomM anywhere.
# ---------------------------------------------------------------------------

const _HEAD := "HTTP/1.1 200 OK\r\nContent-Length: 11\r\n\r\n"
const _BODY := '{"ok":true}'


## A TCP server that accepts one connection and then does as it is told: a list
## of [delay_ms, bytes] steps, followed by silence with the socket HELD OPEN.
##
## Holding it open is the whole point. A server that closes instead ends the
## client's body loop by itself, and every case below would pass green without
## the code under test contributing anything.
class FakeServer extends RefCounted:

	var port := 0
	## Everything the client sent. Read it after stop() — the serve thread owns
	## it until then. Draining is not only for inspection: an upload body larger
	## than the socket buffer would block the CLIENT if nobody ever read it.
	var received := PackedByteArray()
	var _server := TCPServer.new()
	var _thread := Thread.new()
	var _stop := false

	func start(steps: Array) -> bool:
		for p in range(49500, 49560):
			if _server.listen(p, "127.0.0.1") == OK:
				port = p
				break
		if port == 0:
			return false
		_thread.start(_serve.bind(steps))
		return true

	func stop() -> void:
		_stop = true
		if _thread.is_started():
			_thread.wait_to_finish()
		_server.stop()

	func _serve(steps: Array) -> void:
		var peer: StreamPeerTCP = null
		var give_up := Time.get_ticks_msec() + 5000
		while peer == null and Time.get_ticks_msec() < give_up and not _stop:
			if _server.is_connection_available():
				peer = _server.take_connection()
			else:
				OS.delay_msec(5)
		if peer == null:
			return
		peer.poll()
		while peer.get_status() == StreamPeerTCP.STATUS_CONNECTING and not _stop:
			OS.delay_msec(5)
			peer.poll()

		# Let the request land before answering. A canned reply sent before the
		# client has finished writing is fine for HTTP, but this is also where
		# the body gets drained, and the client stalls if it never is.
		var quiet := Time.get_ticks_msec() + 250
		while Time.get_ticks_msec() < quiet and not _stop:
			peer.poll()
			var n := peer.get_available_bytes()
			if n > 0:
				received.append_array(peer.get_data(n)[1])
				quiet = Time.get_ticks_msec() + 60
			else:
				OS.delay_msec(5)

		for step: Array in steps:
			OS.delay_msec(int(step[0]))
			var chunk: PackedByteArray = step[1]
			if chunk.size() > 0:
				peer.put_data(chunk)

		while not _stop:
			peer.poll()
			var more := peer.get_available_bytes()
			if more > 0:
				received.append_array(peer.get_data(more)[1])
			OS.delay_msec(10)
		peer.disconnect_from_host()


## One exchange against a scripted server, run on ITS OWN thread.
##
## The blocking call cannot go on the main thread: a body loop with no deadline
## would pin _ready() itself, and a probe that hangs is worse than no probe —
## nothing left running would ever report the failure. Off-thread, `cap_sec`
## turns that same regression into a red line.
##
## Sentinel results, so a setup failure can never read as a pass:
##   -1 could not listen   -2 could not connect   -3 still blocked at the cap
func _probe(steps: Array, abort: Callable, timeout_sec: float,
			cap_sec: float = 10.0) -> Dictionary:
	var srv := FakeServer.new()
	if not srv.start(steps):
		return {"result": -1}

	var box := {"out": {"result": -2}}
	var url := "http://127.0.0.1:%d" % srv.port
	var t := Thread.new()
	t.start(func() -> void:
		var http := RommHttp.new()
		if http.open(url) == RommHttp.Result.OK:
			box["out"] = http.get_json("/x", PackedStringArray(), abort, timeout_sec)
		http.close())

	var deadline := Time.get_ticks_msec() + int(cap_sec * 1000.0)
	while t.is_alive() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame

	var stuck := t.is_alive()
	# Dropping the server closes the socket, which is what lets a stuck call
	# unwind far enough to be joined.
	srv.stop()
	t.wait_to_finish()
	return {"result": -3} if stuck else box["out"]


## Like _probe, but the caller supplies the request and gets the raw bytes the
## server received back with the result. Composing a multipart body is the part
## of an upload most likely to be wrong, and the only way to check it is to look
## at what actually went down the socket.
##
## Returns {out: Dictionary, request: String} — or {out: {result: -1|-2|-3}}.
func _probe_request(steps: Array, send: Callable, cap_sec: float = 10.0) -> Dictionary:
	var srv := FakeServer.new()
	if not srv.start(steps):
		return {"out": {"result": -1}, "request": ""}

	var box := {"out": {"result": -2}}
	var url := "http://127.0.0.1:%d" % srv.port
	var t := Thread.new()
	t.start(func() -> void:
		var http := RommHttp.new()
		if http.open(url) == RommHttp.Result.OK:
			box["out"] = send.call(http)
		http.close())

	var deadline := Time.get_ticks_msec() + int(cap_sec * 1000.0)
	while t.is_alive() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	var stuck := t.is_alive()
	srv.stop()
	t.wait_to_finish()
	if stuck:
		return {"out": {"result": -3}, "request": ""}
	return {"out": box["out"], "request": _printable(srv.received),
		"raw": srv.received}


## A request rendered so its headers read and its LENGTH still means something.
##
## Not get_string_from_ascii(): a state is arbitrary binary and its first byte
## here is 0x00, which stops that decode dead — the capture came back 178 bytes
## long against a 925-byte body, so every length case failed on the harness
## rather than on the code. Every non-printable becomes ".", so one byte in is
## still one character out.
func _printable(bytes: PackedByteArray) -> String:
	var out := PackedByteArray()
	out.resize(bytes.size())
	for i in range(bytes.size()):
		var b := bytes[i]
		out[i] = b if (b >= 32 and b <= 126) or b == 13 or b == 10 else 46
	return out.get_string_from_ascii()


func _test_http_stalls() -> void:
	# Positive control. The header wait always had a deadline, so this one passing
	# says the fake server and the harness work; if it ever goes red, suspect them
	# before suspecting RommHttp.
	var silent: Dictionary = await _probe([], Callable(), 1.0)
	_eq(int(silent["result"]),
		RommHttp.Result.TIMED_OUT, "http/a server that never answers times out")

	# The freeze itself: headers arrive, three bytes of an eleven-byte body
	# arrive, and then nothing ever does.
	var half: Array = [[0, (_HEAD + "abc").to_utf8_buffer()]]
	var stalled: Dictionary = await _probe(half, Callable(), 1.0)
	_eq(int(stalled["result"]),
		RommHttp.Result.TIMED_OUT, "http/a body that stops mid-stream times out")

	# Same stall, but the caller changes its mind first. A generous timeout so
	# that reaching ABORTED proves the abort ended it and not the clock — this is
	# what lets a teardown join the worker instead of waiting out the server.
	var give_up := Time.get_ticks_msec() + 300
	var aborted: Dictionary = await _probe(half,
		func() -> bool: return Time.get_ticks_msec() > give_up, 30.0)
	_eq(int(aborted["result"]),
		RommHttp.Result.ABORTED, "http/a stalled body answers the abort")

	# The deadline bounds SILENCE, not total transfer. Six chunks 200 ms apart run
	# 1.2 s against a 0.5 s budget and must all get through: a 4 GB ROM outruns
	# any single timeout, so a total-duration cap would abandon healthy downloads.
	var drip: Array = [[0, _HEAD.to_utf8_buffer()]]
	for i in range(6):
		drip.append([200, _BODY.substr(i * 2, 2).to_utf8_buffer()])
	var slow: Dictionary = await _probe(drip, Callable(), 0.5)
	_eq(int(slow["result"]),
		RommHttp.Result.OK, "http/a slow but moving body is not cut off")


func _rm_rf(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	var d := DirAccess.open(path)
	if d == null:
		return
	d.list_dir_begin()
	var n := d.get_next()
	while n != "":
		var child := path.path_join(n)
		if d.current_is_dir():
			_rm_rf(child)
		else:
			DirAccess.remove_absolute(child)
		n = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(path)


# ---------------------------------------------------------------------------
# The global backup switch. This changed SHIPPED behaviour — battery saves used
# to be opt-in per save, defaulting to off — so the exact fallback order is
# worth pinning: an explicit record always wins, and only a save nobody has
# said anything about follows the switch.
# ---------------------------------------------------------------------------

func _test_backup_switch() -> void:
	var cfg := RommConfig.new()
	var sync := RommSaveSync.new()
	sync.config = cfg
	var path := CoreDownloadManager.default_core_root().path_join("save") \
		.path_join("fceumm").path_join("Game").path_join("abc123.srm")

	cfg.backup_enabled = true
	_ok(sync.is_enabled(path), "backup/a save nobody has ruled on follows the switch")
	cfg.backup_enabled = false
	_ok(not sync.is_enabled(path), "backup/and follows it the other way")

	# An explicit answer outranks the switch in BOTH directions. The first is
	# what lets a player keep one save off a shared server; the second is what
	# stops turning the switch off silently un-syncing a save they turned on.
	sync.set_enabled(path, true)
	_ok(sync.is_enabled(path), "backup/an opted-in save ignores the switch being off")
	cfg.backup_enabled = true
	sync.set_enabled(path, false)
	_ok(not sync.is_enabled(path), "backup/an opted-out save ignores the switch being on")

	# A save INSIDE a memory card is keyed separately and has to follow the same
	# ladder — a card's saves were opt-in per slot too.
	var card := CoreDownloadManager.default_core_root().path_join("save") \
		.path_join("memcards").path_join("playstation").path_join("MEMORY CARD.mcr")
	var key := RommSaveSync.card_save_key(card, "BASLUS-00594")
	cfg.backup_enabled = true
	_ok(sync.is_key_enabled(key), "backup/a card save follows the switch too")
	cfg.backup_enabled = false
	_ok(not sync.is_key_enabled(key), "backup/and follows it off")

	# Nothing was persisted by this case beyond the two records it wrote; drop
	# them so a rerun starts where it did.
	sync._state.erase(RommSaveSync.key_for(path))
	sync.save_state()

	# The switch survives a round trip through the file, and an OLD config that
	# has never heard of it comes back ON — that is what makes the default
	# apply to everyone who upgrades rather than only to new installs.
	var fresh := RommConfig.new()
	_ok(fresh.backup_enabled, "backup/a config with no such key defaults on")
	sync.free()


# ---------------------------------------------------------------------------
# RommStates — /api/states, which is NOT /api/saves with a different noun.
#
# Three differences bite, and all three are pinned below: there is no `slot` so
# identity is the filename; deleting is a POST with a list; and there is no
# `overwrite` parameter, so an overwrite has to PUT to a remembered id.
#
# The upload cases read the bytes the server actually received. Composing a
# multipart body is the part most likely to be silently wrong — a missing CRLF
# or a stale Content-Length produces a 200 from some servers and a corrupt file
# on disk, which no response-code check would ever catch.
# ---------------------------------------------------------------------------

const _STATE_ID := "1787000000000-0a1b2c"
## The line ending multipart is specified in, spelled out so the needles below
## read as what they are: every delimiter must be preceded by one.
const _CRLF := "\r\n"


func _test_state_schema() -> void:
	# `screenshot` is a REQUIRED field of StateSchema that may be null, so both
	# shapes arrive in practice and neither may throw.
	var with_shot := RommStates.from_schema({
		"id": 12, "rom_id": 7, "file_name": _STATE_ID + ".state",
		"file_size_bytes": 4456448, "emulator": "pcsx_rearmed",
		"updated_at": "2026-08-17T21:00:00", "created_at": "2026-08-17T20:00:00",
		"screenshot": {"download_path": "/assets/states/12.png",
			"file_name": "12.png", "file_size_bytes": 9000},
	})
	_eq(int(with_shot["id"]), 12, "states/the id comes through")
	_eq(str(with_shot["screenshot_path"]), "/assets/states/12.png",
		"states/and the picture's path")

	var without := RommStates.from_schema({
		"id": 13, "rom_id": 7, "file_name": "someone-elses.state", "screenshot": null})
	_eq(str(without["screenshot_path"]), "", "states/a null screenshot flattens to nothing")

	# Identity is the filename, because RomM gives a state no slot to key on. A
	# name this app did not mint must NOT be adopted: claiming it would take an
	# id we might mint ourselves later, and the two would then collide.
	_eq(RommStates.id_from_filename(_STATE_ID + ".state"),
		_STATE_ID, "states/our own filename yields its id")
	_eq(RommStates.id_from_filename("someone-elses.state"),
		"", "states/a foreign name yields nothing")
	_eq(RommStates.id_from_filename(""), "", "states/and so does an empty one")


func _test_state_upload_body() -> void:
	# Binary, NULs and all, with an ASCII sentinel buried in it: the length cases
	# below prove the body is the size it claims, and the sentinel proves those
	# bytes are the ones the caller handed over rather than a same-sized
	# re-encoding of them.
	var payload := PackedByteArray()
	for i in range(256):
		payload.append(i)
	payload.append_array("STATE-BYTES-HERE".to_utf8_buffer())
	for i in range(256):
		payload.append(255 - i)
	var shot := "PNG-not-really".to_utf8_buffer()

	var both: Dictionary = await _probe_request([[0, (_HEAD + _BODY).to_utf8_buffer()]],
		func(http: RommHttp) -> Dictionary:
			return RommStates.create(http, PackedStringArray(), 7, "pcsx_rearmed",
				_STATE_ID + ".state", payload, shot))
	var req: String = both["request"]
	_ok(bool((both["out"] as Dictionary).get("ok", false)),
		"upload/the call came back", str((both["out"] as Dictionary).get("error", both["out"])))
	_ok(req.begins_with("POST /api/states?rom_id=7&emulator=pcsx_rearmed "),
		"upload/POSTs to /api/states with the rom and emulator", req.left(60))
	_ok(req.contains("Content-Type: multipart/form-data; boundary=----RetroXR"),
		"upload/declares a multipart body")
	# BOTH parts in ONE request — that is the whole reason the server stores the
	# picture against the state instead of beside it.
	_ok(req.contains('name="stateFile"; filename="%s.state"' % _STATE_ID),
		"upload/carries the state part")
	_ok(req.contains('name="screenshotFile"; filename="%s.png"' % _STATE_ID),
		"upload/and the screenshot part")
	_ok(req.contains("Content-Type: image/png"), "upload/the screenshot is declared as a png")
	_ok(req.contains("STATE-BYTES-HERE"), "upload/the state's own bytes are in the body")
	_ok(req.contains("PNG-not-really"), "upload/and the picture's")

	# Every delimiter is preceded by CRLF — RFC 7578's rule, and the one an
	# implementation quietly gets wrong. Asserting it structurally rather than by
	# re-deriving the expected length: comparing the body against its own
	# Content-Length is self-consistent and stays green when a terminator is
	# dropped from BOTH, which is exactly what a mutation of this proved.
	var boundary := _boundary_of(req)
	_ok(not boundary.is_empty(), "upload/there is a boundary", boundary)
	_ok(req.contains(_CRLF + "--%s--" % boundary),
		"upload/the closing delimiter is preceded by CRLF")
	_ok(req.contains(_CRLF + "--%s%sContent-Disposition: form-data; name=\"screenshotFile\"" % [boundary, _CRLF]),
		"upload/and so is the second part's")
	# A stale Content-Length is a different fault: too short and the server reads
	# the rest as the next request, too long and it waits for bytes never sent.
	_eq(_body_len(req), _declared_len(req), "upload/Content-Length matches the body")

	# No picture: one part, and the upload still goes. A thumbnail that failed to
	# encode must never hold a state back.
	var alone: Dictionary = await _probe_request([[0, (_HEAD + _BODY).to_utf8_buffer()]],
		func(http: RommHttp) -> Dictionary:
			return RommStates.create(http, PackedStringArray(), 7, "fceumm",
				_STATE_ID + ".state", payload))
	var req2: String = alone["request"]
	_ok(bool((alone["out"] as Dictionary).get("ok", false)),
		"upload/a state with no picture still uploads")
	_ok(req2.contains('name="stateFile"') and not req2.contains('name="screenshotFile"'),
		"upload/and sends only the one part")
	_eq(_body_len(req2), _declared_len(req2), "upload/its Content-Length matches too")
	_ok(req2.contains(_CRLF + "--%s--" % _boundary_of(req2)),
		"upload/and its one part is terminated")


## The battery-save upload still composes the way it always did. upload_multipart
## became a one-part wrapper over upload_parts when states needed two, and saves
## are the caller that was already shipping — a regression here would corrupt
## every .srm uploaded, silently, with a 200 back from the server.
func _test_save_upload_still_works() -> void:
	var sent: Dictionary = await _probe_request([[0, (_HEAD + _BODY).to_utf8_buffer()]],
		func(http: RommHttp) -> Dictionary:
			return RommSaves.create(http, PackedStringArray(), 7, "fceumm", "slot1",
				"game.srm", "battery".to_utf8_buffer()))
	var req: String = sent["request"]
	_ok(req.begins_with("POST /api/saves?rom_id=7&emulator=fceumm&slot=slot1&overwrite=true "),
		"saves/still POSTs to /api/saves with its slot", req.left(70))
	_ok(req.contains('name="saveFile"; filename="game.srm"'),
		"saves/still names the part saveFile")
	_ok(req.contains("battery"), "saves/still sends the bytes")
	_ok(req.contains(_CRLF + "--%s--" % _boundary_of(req)), "saves/and still terminates the body")
	_eq(_body_len(req), _declared_len(req), "saves/with a Content-Length that matches")


## An Xbox game's saves go up as one archive lifted off the console's hard disk
## (XboxHddSaves), through the same call a battery save does. What differs is
## what the server is told -- the core, the title id as the slot -- and that the
## body is a BINARY file with NULs in its first bytes, which is the kind a
## multipart writer built on strings truncates.
func _test_xbox_archive_upload() -> void:
	var zip := XboxHddSaves.pack({
		"UDATA/TitleMeta.xbx": "Halo".to_utf16_buffer(),
		"UDATA/0123456789AB/slot.sav": PackedByteArray([0, 255, 0, 13, 10, 45, 45, 0]),
	})
	var sent: Dictionary = await _probe_request([[0, (_HEAD + _BODY).to_utf8_buffer()]],
		func(http: RommHttp) -> Dictionary:
			return RommSaves.create(http, PackedStringArray(), 31, XboxHddSaves.CORE,
				"4d530004", "4d530004." + XboxHddSaves.ARCHIVE_EXT, zip))
	var req: String = sent["request"]
	_ok(req.begins_with("POST /api/saves?rom_id=31&emulator=xemu&slot=4d530004&overwrite=true "),
		"xbox/the archive is filed under its game, its core and its title id", req.left(80))
	_ok(req.contains('filename="4d530004.zip"'), "xbox/as a zip named for the title")
	_eq(_body_len(req), _declared_len(req), "xbox/with a Content-Length that matches")
	var raw: PackedByteArray = sent.get("raw", PackedByteArray())
	var at := -1
	for i: int in range(0, raw.size() - zip.size() + 1):
		if raw[i] == zip[0] and raw.slice(i, i + zip.size()) == zip:
			at = i
			break
	_ok(at > 0, "xbox/and every byte of it arrives, NULs and CRLFs included",
		"%d-byte archive not found in a %d-byte request" % [zip.size(), raw.size()])


func _test_state_overwrite_and_delete() -> void:
	var payload := "core".to_utf8_buffer()
	# There is no `overwrite` parameter on /api/states, unlike /api/saves — an
	# overwrite is a PUT to the id the ledger remembers, which is what stops the
	# same filename being uploaded twice.
	var put: Dictionary = await _probe_request([[0, (_HEAD + _BODY).to_utf8_buffer()]],
		func(http: RommHttp) -> Dictionary:
			return RommStates.update(http, PackedStringArray(), 42,
				_STATE_ID + ".state", payload))
	_ok(str(put["request"]).begins_with("PUT /api/states/42 "),
		"overwrite/PUTs to the state's own id", str(put["request"]).left(40))
	_ok(not str(put["request"]).contains("overwrite"), "overwrite/does not ask for overwrite=true")

	# Deleting is POST /api/states/delete with a list. DELETE /api/states/{id}
	# does not exist, and calling it would 404 forever while looking like a
	# server problem.
	var del: Dictionary = await _probe_request([[0, (_HEAD + _BODY).to_utf8_buffer()]],
		func(http: RommHttp) -> Dictionary:
			return RommStates.delete(http, PackedStringArray(), [42, 43]))
	var dreq: String = del["request"]
	_ok(dreq.begins_with("POST /api/states/delete "),
		"delete/POSTs to /api/states/delete", dreq.left(40))
	_ok(dreq.contains("Content-Type: application/json"), "delete/sends json")
	_ok(dreq.contains('{"states":[42,43]}'), "delete/with the ids in a list", dreq.right(40))
	_ok(bool(RommStates.delete(null, PackedStringArray(), [])["ok"]),
		"delete/nothing to delete makes no request at all")


func _test_state_server_only() -> void:
	var sync := RommStateSync.new()
	var core := "__state_selftest"
	var rom := "selftest.nes"
	var mine := StatePaths.state_path(core, rom, _STATE_ID)
	DirAccess.make_dir_recursive_absolute(mine.get_base_dir())
	var f := FileAccess.open(mine, FileAccess.WRITE)
	f.store_string("x")
	f.close()

	var server := [
		{"id": 1, "file_name": _STATE_ID + ".state", "size": 10, "updated_at": "a",
		 "screenshot_path": ""},
		{"id": 2, "file_name": "1787000000001-0a1b2d.state", "size": 20, "updated_at": "b",
		 "screenshot_path": "/assets/2.png"},
		{"id": 3, "file_name": "retroarch-slot1.state", "size": 30, "updated_at": "c",
		 "screenshot_path": ""},
	]
	var only := sync.server_only(core, rom, server)
	_eq(only.size(), 1, "server-only/one row offered")
	if only.size() == 1:
		# Not the one we already have, and not the one another client wrote.
		_eq(str(only[0]["state_id"]), "1787000000001-0a1b2d",
			"server-only/and it is the one we lack")
		_eq(int(only[0]["server_id"]), 2, "server-only/carrying its server id")
		_eq(str(only[0]["screenshot_path"]), "/assets/2.png", "server-only/and its picture")

	# The ledger key is relative to the states root, so it survives the app being
	# moved — the same rule saves follow.
	var key := RommStateSync.key_for(mine)
	_ok(not key.begins_with("/") and not key.contains(":"),
		"server-only/the ledger key is relative", key)
	_ok(key.contains(core) and key.contains(_STATE_ID), "server-only/and names the game", key)

	DirAccess.remove_absolute(mine)
	DirAccess.remove_absolute(mine.get_base_dir())
	sync.free()


## Pulling a state down, and the bookkeeping that keeps it from being pushed
## straight back up again.
func _test_state_restore() -> void:
	var sync := RommStateSync.new()
	var cfg := RommConfig.new()
	cfg.enabled = true
	cfg.base_url = "http://127.0.0.1:1"
	cfg.token = "x"
	cfg.backup_enabled = true
	sync.config = cfg
	var core := "__state_selftest"
	var rom := "selftest.nes"
	var path := StatePaths.state_path(core, rom, _STATE_ID)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("pulled")
	f.close()

	# Fresh off the wire, before anything is recorded: the row must not claim to
	# be backed up.
	_eq(sync.status_for(path), "off", "restore/an unrecorded state is not backed up")

	# What _download_worker reports when a pull lands. Recording the server id is
	# what stops the tab offering to upload a state it has just downloaded — and
	# what lets a later overwrite PUT over the right copy instead of creating a
	# second one.
	sync._download_done(path, true, 99, "")
	_eq(sync.status_for(path), "on", "restore/a pulled state reads as backed up")
	_eq(int(sync.record_for(path).get("server_id", 0)),
		99, "restore/against the server's own id")
	# And it is no longer offered as server-only, because the file now exists.
	_eq(sync.server_only(core, rom, [{"id": 99, "file_name": _STATE_ID + ".state",
			"size": 6, "updated_at": "a", "screenshot_path": ""}]).size(),
		0, "restore/and drops out of the server list")

	# A failed pull records nothing: a row that says "on" with no file behind it
	# is worse than one that says nothing.
	var missing := StatePaths.state_path(core, rom, "1787000000009-0b2c3d")
	sync._download_done(missing, false, 0, "Connection lost")
	_eq(sync.status_for(missing), "off", "restore/a failed pull claims nothing")

	# Deleting locally must drop the ledger entry, or a state minted later at the
	# same path would inherit this server id and PUT over a stranger's copy.
	sync.forget(path)
	_eq(sync.status_for(path), "off", "restore/deleting forgets the server id")

	# With backup switched off the column goes away entirely rather than showing
	# a stale "on" for every row.
	sync._download_done(path, true, 99, "")
	cfg.backup_enabled = false
	_eq(sync.status_for(path), "off", "restore/the switch hides the column")

	sync._state.clear()
	sync.save_state()
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(path.get_base_dir())
	sync.free()


## One ROM, one game entry.
##
## The regression record for a bug found in a real library: add_or_merge_rom
## identified a game by game_id alone, so scraping a ROM that came from RomM
## found no match for the scraper's numeric id and appended a SECOND entry for
## the same file. Whichever entry a reader hit first then decided whether the
## ROM appeared to be on RomM at all — and with it whether save sync and
## save-state backup did anything.
func _test_gamelist_one_entry_per_rom() -> void:
	var sysid := TEST_SYSTEM
	var gl := GamelistManager.new()
	gl._gamelists[sysid] = {"games": []}
	var rom := "./Super Mario Bros. 2 (USA).nes"

	# Downloaded from RomM first, then scraped — the order your library is in.
	gl.add_or_merge_rom(sysid, {"game_id": "romm:93288", "name": "Super Mario Bros. 2",
		"desc": "", "developer": "Nintendo", "publisher": "", "genre": "Platform"},
		{"path": rom, "romname": rom.get_file()})
	gl.add_or_merge_rom(sysid, {"game_id": "1248", "name": "Super Mario Bros. 2",
		"desc": "Mario in a dream world.", "developer": "Nintendo",
		"publisher": "Nintendo", "genre": "Platform"},
		{"path": rom, "romname": rom.get_file()})

	var games: Array = gl._gamelists[sysid]["games"]
	_eq(games.size(), 1, "gamelist/scraping a RomM rom does not add a second entry")
	if games.size() == 1:
		# The RomM link is load-bearing and the scraper id is not, so the scrape
		# must not take it away.
		_eq(str(games[0].get("game_id", "")), "romm:93288", "gamelist/and keeps the RomM id")
		# ...while the description it brought is kept, rather than the entry
		# holding a RomM id and no metadata.
		_eq(str(games[0].get("desc", "")),
			"Mario in a dream world.", "gamelist/while adopting the scraped description")
		_eq((games[0].get("roms", []) as Array).size(), 1, "gamelist/and lists the rom once")

	# The other order: scraped first, downloaded second. This is the one that
	# used to leave rom_id_for answering 0 for a ROM that IS on the server.
	var gl2 := GamelistManager.new()
	gl2._gamelists[sysid] = {"games": []}
	gl2.add_or_merge_rom(sysid, {"game_id": "1248", "name": "Super Mario Bros. 2",
		"desc": "Mario in a dream world.", "developer": "", "publisher": "", "genre": ""},
		{"path": rom, "romname": rom.get_file()})
	gl2.add_or_merge_rom(sysid, {"game_id": "romm:93288", "name": "Super Mario Bros. 2",
		"desc": "", "developer": "", "publisher": "", "genre": ""},
		{"path": rom, "romname": rom.get_file()})
	var games2: Array = gl2._gamelists[sysid]["games"]
	_eq(games2.size(), 1, "gamelist/downloading a scraped rom does not add one either")
	if games2.size() == 1:
		_eq(str(games2[0].get("game_id", "")),
			"romm:93288", "gamelist/and upgrades it to the RomM id")
		# The download must not wipe what the scrape wrote — the downloader
		# sends desc "" and would otherwise blank it.
		_eq(str(games2[0].get("desc", "")),
			"Mario in a dream world.", "gamelist/without erasing the description")

	# Two different games still get two entries. The merge keys on the ROM, so a
	# rule that folded these together would be far worse than the bug.
	gl2.add_or_merge_rom(sysid, {"game_id": "1246", "name": "Super Mario Bros. 3",
		"desc": "", "developer": "", "publisher": "", "genre": ""},
		{"path": "./Super Mario Bros. 3 (USA).nes", "romname": "Super Mario Bros. 3 (USA).nes"})
	_eq((gl2._gamelists[sysid]["games"] as Array).size(),
		2, "gamelist/a different rom is still its own entry")

	# A second regional copy of the SAME game joins its entry rather than
	# starting a new one — that is what the game_id match is still there for.
	gl2.add_or_merge_rom(sysid, {"game_id": "romm:93288", "name": "Super Mario Bros. 2",
		"desc": "", "developer": "", "publisher": "", "genre": ""},
		{"path": "./Super Mario Bros. 2 (Europe).nes", "romname": "smb2eu.nes"})
	var smb2: Dictionary = gl2._gamelists[sysid]["games"][0]
	_eq((smb2.get("roms", []) as Array).size(),
		2, "gamelist/another region joins the same game")
	gl._gamelists.clear()
	gl2._gamelists.clear()


## Repairing a list that is already split, which every existing install has.
func _test_gamelist_dedupe() -> void:
	var sysid := TEST_SYSTEM
	var gl := GamelistManager.new()
	# Exactly the shape found in the real nes/gamelist.json: a romm entry and a
	# scraper entry for one file, plus one entry listing the same ROM twice
	# under two spellings.
	gl._gamelists[sysid] = {"games": [
		{"game_id": "romm:90988", "name": "1943 (USA)", "desc": "",
		 "roms": [{"path": "./1943.nes", "preferred": true}]},
		{"game_id": "1468", "name": "1943", "desc": "Shoot em up",
		 "roms": [{"path": "./1943.nes"}]},
		{"game_id": "1248", "name": "Super Mario Bros. 2", "desc": "Dream world",
		 "roms": [{"path": "./smb2.nes", "preferred": true}, {"path": "./SMB2.NES"}]},
	]}
	var folded := gl.dedupe(sysid)
	var games: Array = gl._gamelists[sysid]["games"]
	_eq(folded, 1, "dedupe/the split pair became one")
	_eq(games.size(), 2, "dedupe/leaving two games")
	_eq(str(games[0].get("game_id", "")), "romm:90988", "dedupe/under the RomM id")
	_eq(str(games[0].get("desc", "")),
		"Shoot em up", "dedupe/keeping the scraped description")
	_eq((games[0].get("roms", []) as Array).size(), 1, "dedupe/and one rom")
	if OS.get_name() in ["Windows", "macOS"]:
		# Same file, two spellings — one row.
		_eq((games[1].get("roms", []) as Array).size(),
			1, "dedupe/a case-variant duplicate rom is dropped")
		_ok(bool((games[1].get("roms", [])[0] as Dictionary).get("preferred", false)),
			"dedupe/and the kept one is still preferred")
	else:
		# Two genuinely different files on a case-sensitive filesystem.
		_eq((games[1].get("roms", []) as Array).size(),
			2, "dedupe/case-distinct roms are left alone")

	# Idempotent: running it again changes nothing.
	_eq(gl.dedupe(sysid), 0, "dedupe/a clean list folds nothing")
	gl._gamelists.clear()

	_test_gamelist_dedupe_is_the_old_fold()


## dedupe was O(n²) -- every entry copied and scanned every entry before it --
## and runs after every download and every scrape: 1.7 s for a 1,000-game list
## on a Quest 3. The linear one must fold exactly as that one did, so the old
## loop is kept here verbatim and both are run over random lists built to split
## games every way it has to cope with: shared ROMs, chains of them, the same
## file under two spellings, blank paths, a ROM repeated inside one entry.
func _test_gamelist_dedupe_is_the_old_fold() -> void:
	var rng := RandomNumberGenerator.new()
	var mismatch := ""
	var folded_any := 0
	for seed_i in 300:
		rng.seed = 7000 + seed_i
		var games := _random_split_gamelist(rng)
		var gl := GamelistManager.new()
		gl._gamelists[TEST_SYSTEM] = {"games": games.duplicate(true)}
		var got_removed := gl.dedupe(TEST_SYSTEM)
		var want_games := games.duplicate(true)
		var want_removed := _dedupe_as_it_was(want_games)
		var got := JSON.stringify(gl._gamelists[TEST_SYSTEM]["games"])
		if got_removed != want_removed or got != JSON.stringify(want_games):
			mismatch = "seed %d: folded %d, the old fold %d" % [7000 + seed_i, got_removed, want_removed]
			break
		folded_any += 1 if want_removed > 0 else 0
	_ok(mismatch.is_empty() and folded_any > 100,
		"dedupe/the linear fold gives the old fold's answer on 300 random lists",
		mismatch if not mismatch.is_empty() else "only %d lists folded anything" % folded_any)

	# The key it looks paths up by must call two paths equal exactly when
	# _same_rom_path does, awkward letters included.
	var names := ["a.nes", "A.NES", "ſ.nes", "S.nes", "s.nes", "ß.nes", "SS.nes",
		"İ.nes", "i.nes", "I.nes", "ı.nes", "K.nes", "k.nes", "K.nes", "Ω.nes", "ω.nes", ""]
	var disagree := ""
	for a: String in names:
		for b: String in names:
			var same := GamelistManager._same_rom_path(a, b) and not a.is_empty()
			var keyed := GamelistManager._path_key(a) == GamelistManager._path_key(b) \
				and not a.is_empty()
			if same != keyed:
				disagree = "%s / %s" % [a, b]
	_eq(disagree, "", "dedupe/its path key agrees with _same_rom_path")


## A gamelist split the ways real ones were: from a pool of paths smaller than
## the ROMs drawn from it, some spelt in another case, some blank.
func _random_split_gamelist(rng: RandomNumberGenerator) -> Array:
	var n := rng.randi_range(1, 40)
	var pool: Array[String] = []
	for i in maxi(1, int(n * 1.3)):
		pool.append("./Game %02d (USA).nes" % i)
	var games: Array = []
	for i in n:
		var roms: Array = []
		for j in rng.randi_range(1, 3):
			var p: String = pool[rng.randi_range(0, pool.size() - 1)]
			var roll := rng.randf()
			if roll < 0.15:
				p = p.to_upper()
			elif roll < 0.2:
				p = ""
			var r := {"path": p}
			if rng.randf() < 0.4:
				r["preferred"] = true
			roms.append(r)
		var g := {"game_id": ["romm:%d" % i, "ss:%d" % i, ""][rng.randi_range(0, 2)],
			"name": ["", "Game %d" % i][rng.randi_range(0, 1)],
			"desc": ["", "A game."][rng.randi_range(0, 1)],
			"roms": roms}
		if rng.randf() < 0.3:
			g["scraped"] = true
		games.append(g)
	return games


## GamelistManager.dedupe before it went linear, word for word but for taking
## the list rather than a systemid.
func _dedupe_as_it_was(games: Array) -> int:
	var removed := 0
	for gi in range(games.size() - 1, 0, -1):
		var g: Dictionary = games[gi]
		var target: Dictionary = {}
		for r: Dictionary in g.get("roms", []):
			target = GamelistManager._game_holding_rom(games.slice(0, gi), str(r.get("path", "")))
			if not target.is_empty():
				break
		if target.is_empty():
			continue
		target["game_id"] = GamelistManager._best_game_id(
			str(target.get("game_id", "")), str(g.get("game_id", "")))
		for field: String in ["name", "desc", "developer", "publisher", "genre"]:
			target[field] = GamelistManager._keep_better(
				str(target.get(field, "")), str(g.get(field, "")))
		if bool(g.get("scraped", false)):
			target["scraped"] = true
		var into: Array = target.get("roms", [])
		for r: Dictionary in g.get("roms", []):
			if GamelistManager._game_holding_rom([target], str(r.get("path", ""))).is_empty():
				into.append(r)
		target["roms"] = into
		games.remove_at(gi)
		removed += 1

	for g: Dictionary in games:
		var roms: Array = g.get("roms", [])
		for i in range(roms.size() - 1, 0, -1):
			var dup := false
			for j in range(i):
				if GamelistManager._same_rom_path(str((roms[i] as Dictionary).get("path", "")),
						str((roms[j] as Dictionary).get("path", ""))):
					if bool((roms[i] as Dictionary).get("preferred", false)):
						(roms[j] as Dictionary)["preferred"] = true
					dup = true
					break
			if dup:
				roms.remove_at(i)
		g["roms"] = roms
	return removed


## One row per downloaded game in the ROM list: its variants fold behind the
## preferred copy. Shaped like the Sega CD page that asked for it, where Mickey
## Mania's full game, two magazine demos and the USA disc were four rows.
func _test_collapse_variants() -> void:
	var sysid := TEST_SYSTEM
	var gl := GamelistManager.new()
	gl._gamelists[sysid] = {"games": [
		{"game_id": "12707", "name": "Mickey Mania", "roms": [
			{"path": "./Mickey Mania (Europe).chd"},
			{"path": "./Mickey Mania (Europe) (Demo) (Mega Sega).chd", "preferred": true},
			{"path": "./Mickey Mania (USA).chd"}]},
		{"game_id": "romm:1", "name": "Sonic CD", "roms": [
			{"path": "./Sonic CD (USA).cue", "preferred": true}]},
	]}
	var dir := RomLibrary.rom_dir_for_system(sysid)
	var row := func(file: String) -> Dictionary:
		return {"source": "both", "index": -1, "path": dir.path_join(file), "label": file}
	var games := gl.games_with_variants(sysid)
	_ok(games.has(GamelistManager.rom_path_key(dir.path_join("Mickey Mania (USA).chd")))
		and not games.has(GamelistManager.rom_path_key(dir.path_join("Sonic CD (USA).cue"))),
		"variants/only a game holding more than one ROM is in the map")

	var out := GamelistManager.collapse_variant_rows(sysid, [
		{"source": "server", "index": 3, "path": "", "label": "Mickey Mania"},
		row.call("Mickey Mania (Europe).chd"),
		row.call("Mickey Mania (Europe) (Demo) (Mega Sega).chd"),
		row.call("Mickey Mania (USA).chd"),
		row.call("Sonic CD (USA).cue"),
	], games)
	_eq(out.size(), 3, "variants/three downloaded discs of one game are one row")
	_eq(str(_at(out, 0).get("path", "x")), "", "variants/a server-only row is never folded")
	_eq(str(_at(out, 1).get("path", "")).get_file(), "Mickey Mania (Europe) (Demo) (Mega Sega).chd",
		"variants/the preferred copy stands for the game, where its first row was")
	_eq(int(_at(out, 1).get("variants", 0)), 3, "variants/and carries how many the game holds")
	_eq(str(_at(out, 2).get("path", "")).get_file(), "Sonic CD (USA).cue",
		"variants/a one-ROM game keeps its row")
	_ok(not _at(out, 2).has("variants"), "variants/with no count")

	var filtered := GamelistManager.collapse_variant_rows(sysid, [
		row.call("Mickey Mania (USA).chd"),
		row.call("Mickey Mania (Europe).chd"),
	], games)
	_eq(filtered.size(), 1, "variants/a filtered page still folds")
	_eq(str(_at(filtered, 0).get("path", "")).get_file(), "Mickey Mania (USA).chd",
		"variants/with the preferred copy off the page, the first listed stands in")

	var same := GamelistManager.rom_path_key("C:/Roms/Game.CHD") \
		== GamelistManager.rom_path_key("c:/roms/game.chd")
	_eq(same, OS.get_name() in ["Windows", "macOS"],
		"variants/a path key ignores case exactly where the filesystem does")
	gl._gamelists.clear()


## Matching a hand-copied ROM to the server's copy by content hash.
##
## This is the regression record for the bug that made state backup look absent:
## gamelist.json only carries a "romm:" id for a ROM DOWNLOADED from RomM, a
## hand-copied one carries a scraper id that looks similar and means something
## else, so rom_id_for answered 0 and everything keyed on it silently did nothing
## — while the server held the very same game.
func _test_rom_id_resolve() -> void:
	var sync := RommSaveSync.new()
	add_child(sync)
	var dir := CoreDownloadManager.default_core_root().path_join("temp")
	DirAccess.make_dir_recursive_absolute(dir)
	var rom := dir.path_join("__resolve_selftest.nes")
	var f := FileAccess.open(rom, FileAccess.WRITE)
	f.store_string("cartridge bytes")
	f.close()

	_eq(sync.resolved_rom_id("nes", rom), -1, "resolve/never asked reads as unknown")

	# Which HTTP outcomes count as the server having ANSWERED. A 404 does — it
	# is how by-hash says "not in the library" — and everything that went wrong
	# on the way does not, or a server that was briefly down would permanently
	# mark half the shelf as unavailable.
	_ok(RommSaveSync.is_hash_answer(RommHttp.Result.OK, 200), "resolve/a 200 is an answer")
	_ok(RommSaveSync.is_hash_answer(RommHttp.Result.HTTP_ERROR, 404),
		"resolve/a 404 is an answer too")
	_ok(not RommSaveSync.is_hash_answer(RommHttp.Result.TIMED_OUT, 0), "resolve/a timeout is not")
	_ok(not RommSaveSync.is_hash_answer(RommHttp.Result.REQUEST_FAILED, 0),
		"resolve/nor a dropped connection")
	_ok(not RommSaveSync.is_hash_answer(RommHttp.Result.HTTP_ERROR, 500),
		"resolve/nor a server error")
	_ok(not RommSaveSync.is_hash_answer(RommHttp.Result.HTTP_ERROR, 401),
		"resolve/nor being signed out")

	# A real answer is recorded, and rom_id_for starts answering for it — that is
	# what lets the flush path use it without ever hashing anything itself.
	sync._id_done("nes", rom, 93288, true)
	_eq(sync.resolved_rom_id("nes", rom), 93288, "resolve/a hit is remembered")
	_eq(sync.rom_id_for("nes", rom), 93288, "resolve/and rom_id_for adopts it")

	# A 404 IS an answer — it is how by-hash says "not in the library" — and it
	# costs the server the same full search a hit does. Not caching it meant
	# every homebrew re-searched from scratch on every panel open, measured at
	# 78 s a time.
	var other := dir.path_join("__resolve_selftest2.nes")
	var f2 := FileAccess.open(other, FileAccess.WRITE)
	f2.store_string("homebrew")
	f2.close()
	sync._id_done("nes", other, 0, true)
	_eq(sync.resolved_rom_id("nes", other), 0, "resolve/a miss is remembered too")

	# A lookup that died on the network must NOT be remembered: caching that as
	# "RomM does not have this game" would be permanent, and wrong the moment
	# the server came back.
	var third := dir.path_join("__resolve_selftest3.nes")
	var f3 := FileAccess.open(third, FileAccess.WRITE)
	f3.store_string("unreachable")
	f3.close()
	sync._id_done("nes", third, 0, false)
	_eq(sync.resolved_rom_id("nes", third),
		-1, "resolve/an unanswered lookup is not remembered")

	# A file replaced under the same name is a different ROM. Answering for the
	# old one would attach this game's saves to another game on the server.
	await get_tree().create_timer(1.2).timeout
	var f4 := FileAccess.open(rom, FileAccess.WRITE)
	f4.store_string("a completely different dump, different length")
	f4.close()
	_eq(sync.resolved_rom_id("nes", rom),
		-1, "resolve/a replaced file invalidates its answer")

	# The answer must never arrive synchronously. Half of them come off a worker
	# and half straight out of the cache, and a caller that connects the signal
	# after calling — which reads perfectly naturally — would miss only the fast
	# ones. That trap cost a probe run before it was closed.
	sync._id_done("nes", other, 0, true)
	var seen: Array = []
	sync.resolve_rom_id("nes", other)
	_ok(seen.is_empty(), "resolve/a cached answer does not fire before the caller can listen")
	sync.rom_id_resolved.connect(func(_s: String, p: String, i: int) -> void:
		seen.append([p, i]))
	var spins := 0
	while seen.is_empty() and spins < 60:
		await get_tree().process_frame
		spins += 1
	_ok(not seen.is_empty(), "resolve/but it does arrive")

	for p: String in [rom, other, third]:
		DirAccess.remove_absolute(p)
	sync.queue_free()


## The multipart boundary a request declared, or "".
func _boundary_of(req: String) -> String:
	var at := req.find("boundary=")
	if at < 0:
		return ""
	var rest := req.substr(at + 9)
	var end := rest.find("\r")
	return rest.left(end) if end > 0 else rest


## Bytes after the blank line that ends the headers.
func _body_len(req: String) -> int:
	var at := req.find("\r\n\r\n")
	return req.length() - at - 4 if at >= 0 else -1


## What the Content-Length header claimed.
func _declared_len(req: String) -> int:
	var at := req.find("Content-Length: ")
	if at < 0:
		return -2
	var rest := req.substr(at + 16)
	var end := rest.find("\r")
	return int(rest.left(end) if end > 0 else rest)


# ---------------------------------------------------------------------------
# RommHttp.describe_error — the one place a failed RomM request is put into
# words. It used to be four copies, and nothing asserted any of them, so a
# reworded branch could go out without a single test noticing.
# ---------------------------------------------------------------------------

func _test_error_vocabulary() -> void:
	var D: Callable = RommHttp.describe_error
	var HTTP: int = RommHttp.Result.HTTP_ERROR

	_eq(D.call(RommHttp.Result.CONNECT_FAILED, 0), "Connection lost",
		"errors/a dead connection")
	_eq(D.call(RommHttp.Result.REQUEST_FAILED, 0),
		"Connection lost", "errors/a refused request reads the same as a dead one")
	_eq(D.call(RommHttp.Result.TIMED_OUT, 0), "The server took too long to answer",
		"errors/a silent server")
	_eq(D.call(RommHttp.Result.WRITE_FAILED, 0), "Not enough space, or the disk is unwritable",
		"errors/a full disk")
	_eq(D.call(RommHttp.Result.ABORTED, 0), "Cancelled", "errors/the player cancelled")

	# The transport result wins over the code: a cancelled transfer often carries
	# whatever status had already come back, and reporting that would be a lie.
	_eq(D.call(RommHttp.Result.ABORTED, 500),
		"Cancelled", "errors/a transport failure outranks any status code")

	_eq(D.call(HTTP, 401), "Sign in to RomM again", "errors/an expired token")
	_eq(D.call(HTTP, 403),
		"Sign in to RomM again", "errors/and a forbidden one says the same by default")
	_eq(D.call(HTTP, 404), "No longer on the server", "errors/a deleted item")
	_eq(D.call(HTTP, 503), "Server error (503)",
		"errors/a server fault names the code")
	_eq(D.call(HTTP, 418),
		"RomM refused the request (418)", "errors/anything else falls through with its code")

	# Both overrides. The upload wording is the reason this is a parameter and
	# not a fifth copy: a QR-paired token with no write access will never be able
	# to upload, so "sign in again" would send that player round a loop.
	var upload := "RomM will not accept uploads from this device — its sign-in has no write access"
	_eq(D.call(HTTP, 403, upload),
		upload, "errors/an upload endpoint can say why a 403 is permanent")
	_eq(D.call(HTTP, 400, "Sign in to RomM again", "Server refused the download (%d)"),
		"Server refused the download (400)",
		"errors/and a download endpoint can name itself")
	_eq(D.call(HTTP, 404, upload),
		"No longer on the server", "errors/an override does not leak into the other branches")


# ---------------------------------------------------------------------------
# Ghost rows — a RomM record whose file the server has lost.
#
# The shipped bug: extracting archives on the server left RomM holding a row for
# each .7z it no longer had, beside a new row for the .ndd it produced. Half a
# 64DD platform was those. They 404 at the web server rather than at the API,
# and neither refresh could clear them — a delta merge only adds and overwrites,
# and a full sync re-fetched them because RomM still lists them.
# ---------------------------------------------------------------------------

func _test_ghost_rows() -> void:
	# --- what may enter the index --------------------------------------------
	_ok(not RommCatalog.skips_item({"fs_name": "Game.z64", "id": 1}),
		"ghost/a plain row is indexed")
	_ok(RommCatalog.skips_item({"fs_name": "Gone.7z", "id": 2, "missing_from_fs": true}),
		"ghost/a row the server lost is not")
	_ok(not RommCatalog.skips_item({"fs_name": "Game.z64", "missing_from_fs": false}),
		"ghost/false is present, not missing")
	# RomM sends nulls for plenty of fields, and a null must not read as gone —
	# that would empty the index against any server that omits the flag.
	_ok(not RommCatalog.skips_item({"fs_name": "Game.z64", "missing_from_fs": null}),
		"ghost/null is not missing")
	_ok(RommCatalog.skips_item({"fs_name": ".media", "id": 3}),
		"ghost/dot-directories still skipped")

	# --- the query asks the server to leave them out --------------------------
	var cat := RommCatalog.new()
	var path := cat._page_path(143, 0, "", true, 1000)
	_ok(path.contains("&missing=false"), "ghost/the page query excludes missing rows", path)

	# --- reading a page of the deletion sweep ---------------------------------
	var good := RommCatalog.missing_ids_in_page([
		{"id": 80159, "missing_from_fs": true},
		{"id": 80161, "missing_from_fs": true},
		{"id": 0, "missing_from_fs": true},     # no id to act on
	])
	_ok(bool(good["trusted"]), "ghost/a page of lost rows is trusted")
	_eq(Array(good["ids"] as PackedInt32Array), [80159, 80161], "ghost/and yields their ids")

	# The load-bearing one. A server too old for the `missing` filter ignores it
	# and answers with the whole platform; acting on that would delete every row
	# the player has. One unflagged row condemns the page.
	var stale := RommCatalog.missing_ids_in_page([
		{"id": 80159, "missing_from_fs": true},
		{"id": 80160, "missing_from_fs": false},
	])
	_ok(not bool(stale["trusted"]), "ghost/a page holding a present row is not trusted")
	_eq((stale["ids"] as PackedInt32Array).size(), 0, "ghost/and yields nothing at all")

	# --- who survives the sweep ----------------------------------------------
	var lines := {80159: "a", 80160: "b", 80171: "c"}
	# 80171 is already downloaded. Its file is still a playable game whatever the
	# server has lost, and the browser hides cache-owned files that have no index
	# row — so removing it would take the player's own copy out of the list.
	var went := RommCatalog.drop_ghosts(lines, PackedInt32Array([80159, 80171]),
		PackedInt64Array([80171]))
	_eq(went, 1, "ghost/only the undownloaded ghost goes")
	_ok(not lines.has(80159), "ghost/the ghost is gone", str(lines.keys()))
	_ok(lines.has(80171), "ghost/a downloaded ghost is kept", str(lines.keys()))
	_ok(lines.has(80160), "ghost/an untouched row is untouched", str(lines.keys()))

	var none := {80159: "a"}
	_eq(RommCatalog.drop_ghosts(none, PackedInt32Array(), PackedInt64Array()),
		0, "ghost/an empty sweep removes nothing")
	_eq(none.size(), 1, "ghost/and leaves the index alone")

	cat.free()


# ---------------------------------------------------------------------------
# sync_aborted means a running sync was stopped — nothing else.
#
# The shipped bug: _finish never joins, so a sync that ended on its own left its
# Thread parked in the catalog, and abort_sync announced joining it as a stop.
# Every quit put up "Stopped syncing" (empty name: the systemid was already
# cleared), through the SPAWN tab's toasts, which had left the tree before the
# catalog — "Cannot call method 'create_timer' on a null value". And every sync
# after the first announced one from inside sync_platform, which pumped the
# queue re-entrantly and orphaned the next platform's running Thread.
# ---------------------------------------------------------------------------

func _test_sync_stop_announce() -> void:
	var cat := RommCatalog.new()
	var heard: Array[String] = []
	cat.sync_aborted.connect(func(sid: String) -> void: heard.append(sid))
	# The worker's own abort check, capped so a broken abort cannot hang the run.
	var worker := func() -> void:
		var until := Time.get_ticks_msec() + 5000
		while not cat._abort and Time.get_ticks_msec() < until:
			OS.delay_msec(1)

	# --- a finished, unjoined thread is not a stop ---------------------------
	cat._thread = Thread.new()
	cat._thread.start(func() -> void: pass)
	var deadline := Time.get_ticks_msec() + 2000
	while cat._thread.is_alive() and Time.get_ticks_msec() < deadline:
		OS.delay_msec(1)
	cat.abort_sync()
	_eq(heard.size(), 0, "syncstop/joining a finished sync announces nothing")
	_ok(cat._thread == null, "syncstop/and still joins it")

	# --- the control: a running one is ---------------------------------------
	cat._syncing_systemid = TEST_SYSTEM
	cat._thread = Thread.new()
	cat._thread.start(worker)
	cat.abort_sync()
	_eq(str(heard), str([TEST_SYSTEM]), "syncstop/stopping a running sync announces it")

	# --- teardown stops it without a word ------------------------------------
	heard.clear()
	var holder := Node.new()
	add_child(holder)
	holder.add_child(cat)
	cat._syncing_systemid = TEST_SYSTEM
	cat._thread = Thread.new()
	cat._thread.start(worker)
	remove_child(holder)
	_ok(cat._thread == null, "syncstop/leaving the tree joins a running sync")
	_eq(heard.size(), 0, "syncstop/and does not announce it")
	holder.free()


# ---------------------------------------------------------------------------
# Rewriting an index in place. The jsonl and its six sidecars are read by
# OFFSET, so one of them left a row out of step from the others does not fail —
# it shows the wrong game for every row after the join.
# ---------------------------------------------------------------------------

func _test_index_rewrite() -> void:
	var dir := RommCatalog.index_dir(TEST_SYSTEM)
	_rm_rf(dir)
	DirAccess.make_dir_recursive_absolute(dir)

	var cat := RommCatalog.new()
	var lines := {
		11: JSON.stringify({"id": 11, "name": "Alpha", "sort_name": "alpha",
			"fs_name": "Alpha.z64", "regions": ["USA"]}),
		22: JSON.stringify({"id": 22, "name": "Beta", "sort_name": "beta",
			"fs_name": "Beta.7z", "regions": ["Japan"]}),
		33: JSON.stringify({"id": 33, "name": "Gamma", "sort_name": "gamma",
			"fs_name": "Gamma.ndd", "regions": []}),
	}
	var written := RommCatalog._write_index(dir, RommCatalog._rows_from_lines(lines))
	_eq(str(written["error"]), "", "rewrite/three rows written")
	_eq(int(written["total"]), 3, "rewrite/total counted")
	RommCatalog._write_text(RommCatalog.meta_path(TEST_SYSTEM), JSON.stringify({
		"total": 3, "shown": 3, "updated_after": "2026-08-26T22:43:21+00:00",
		"group_by_meta_id": false, "platform_id": 143,
	}, "\t"))

	_eq(cat.remove_rows(TEST_SYSTEM, [999]),
		0, "rewrite/removing an absent id changes nothing")

	# The row dropped is the MIDDLE one, so a sidecar left unrewritten still has
	# the right length and the wrong contents.
	_eq(cat.remove_rows(TEST_SYSTEM, [22]), 1, "rewrite/one row removed")

	_ok(cat.load_index(TEST_SYSTEM), "rewrite/index still loads")
	_eq(cat.count(), 2, "rewrite/two rows left")
	_eq([cat.rom_id_at(0), cat.rom_id_at(1)], [11, 33], "rewrite/ids in order")
	_eq([cat.name_at(0), cat.name_at(1)], ["Alpha", "Gamma"], "rewrite/names follow the ids")
	_eq([cat.fs_basename_at(0), cat.fs_basename_at(1)],
		["alpha", "gamma"], "rewrite/fs sidecar follows too")
	_eq([cat.fs_ext_at(0), cat.fs_ext_at(1)], ["z64", "ndd"], "rewrite/extensions follow")
	_eq(Array(cat.regions_at(0)), ["USA"], "rewrite/regions follow")
	# The offsets sidecar is the one that silently shows the wrong game.
	_eq(str(cat.row(1).get("name", "")), "Gamma", "rewrite/row 1 seeks to its own line")
	_eq(Array(cat.search("Beta")), [], "rewrite/the removed row is unsearchable")
	_eq(Array(cat.search("Gamma")), [1], "rewrite/a survivor is still searchable")

	var meta := RommCatalog.read_meta(TEST_SYSTEM)
	_eq(int(meta.get("total", -1)), 2, "rewrite/meta total follows")
	# The watermark belongs to the sync. A rewrite that reset it would make the
	# next delta re-fetch the whole platform.
	_eq(str(meta.get("updated_after", "")),
		"2026-08-26T22:43:21+00:00", "rewrite/meta watermark preserved")
	_eq(int(meta.get("platform_id", 0)), 143, "rewrite/meta platform preserved")

	cat.unload_index()
	cat.free()
	_rm_rf(dir)


## "pokemon" found no "Pokémon": the search compared accents literally.
func _test_accent_search() -> void:
	_eq(SearchFold.fold("Pokémon"), "pokemon", "accents/fold drops the accent")
	_eq(SearchFold.fold("POKÉMON"), "pokemon", "accents/fold lowers an accented capital")
	_eq(SearchFold.fold("Pokémon"), "pokemon", "accents/fold drops a combining mark")
	_eq(SearchFold.fold("Straße"), "strasse", "accents/ß folds to ss")
	_eq(SearchFold.fold("Ærøskøbing"), "aeroskobing", "accents/æ and ø fold")
	_eq(SearchFold.fold("ŁÓDŹ"), "lodz", "accents/Latin Extended-A capitals fold")
	_eq(SearchFold.fold("ポケモン"), "ポケモン", "accents/kana passes through")
	_eq(SearchFold.fold("Mega Man 2"), "mega man 2", "accents/ASCII is only lowercased")

	var dir := RommCatalog.index_dir(TEST_SYSTEM)
	_rm_rf(dir)
	DirAccess.make_dir_recursive_absolute(dir)
	var write := func(names: Array) -> void:
		var lines := {}
		for i in names.size():
			var id := (i + 1) * 11
			lines[id] = JSON.stringify({"id": id, "name": names[i],
				"sort_name": str(names[i]).to_lower(), "fs_name": "%d.gb" % id, "regions": []})
		var written := RommCatalog._write_index(dir, RommCatalog._rows_from_lines(lines))
		_eq(str(written["error"]), "", "accents/index written")

	var blue := "Pokémon Blue Version (France)"
	var puzzle := "Pokemon Puzzle League"
	var yellow := "POKÉMON YELLOW"
	var gold := "Pokémon Gold"
	var poko := "Peke to Poko no Daruman Busters"
	write.call([blue, puzzle, yellow, gold, poko])

	var cat := RommCatalog.new()
	var found := func(term: String) -> Array:
		var got: Array = []
		for i: int in cat.search(term):
			got.append(cat.name_at(i))
		got.sort()
		return got
	var sorted := func(names: Array) -> Array:
		var s := names.duplicate()
		s.sort()
		return s

	_ok(cat.load_index(TEST_SYSTEM), "accents/index loads")
	_eq(found.call("pokemon"), sorted.call([blue, puzzle, yellow, gold]),
		"accents/pokemon finds every spelling")
	_eq(found.call("Pokémon"), sorted.call([blue, puzzle, yellow, gold]),
		"accents/an accented query finds the plain spelling")
	_eq(found.call("émon gold"), [gold], "accents/a composed query finds a decomposed name")
	_eq(found.call("pok"), sorted.call([blue, puzzle, yellow, gold, poko]),
		"accents/a prefix still matches")
	_ok(blue in found.call("pokemon"), "accents/the row keeps its accented name")

	# Same row count, different names: a fold kept from the last platform would
	# still answer for the old one.
	cat.unload_index()
	write.call(["Alpha", "Beta", "Gamma", "Delta", "Epsilon"])
	_ok(cat.load_index(TEST_SYSTEM), "accents/replacement index loads")
	_eq(found.call("pokemon"), [], "accents/a reloaded index is folded afresh")
	_eq(found.call("gamma"), ["Gamma"], "accents/the replacement is searchable")

	cat.unload_index()
	cat.free()
	_rm_rf(dir)


## Which file a downloaded group is actually launched from.
##
## The stale-archive case is the one that shipped: a title fetched from RomM as a
## .zip is unpacked and the archive deleted, but the group still NAMES the .zip
## through fs_name. Handing that to a core hands it a path with no file behind
## it, and the machine refuses to start with nothing on screen to explain why --
## the row it came from looks entirely normal. A BS-X pack downloaded from the
## server did exactly this.
func _test_launch_path() -> void:
	var systemid := "__romm_selftest"
	var dir := RomLibrary.rom_dir_for_system(systemid)
	DirAccess.make_dir_recursive_absolute(dir)
	var real := "Game.bs"
	var f := FileAccess.open(dir.path_join(real), FileAccess.WRITE)
	if f != null:
		f.store_buffer(PackedByteArray([0, 1, 2, 3]))
		f.close()

	var one_member := {"systemid": systemid, "members": [{"path": real}]}

	# The archive it arrived in is gone, so naming it must not win.
	var stale := one_member.duplicate(true)
	stale["fs_name"] = "Game.zip"
	_eq(RommCacheManifest.launch_path(systemid, stale),
		dir.path_join(real), "launch/ a deleted archive falls through to the member")

	# A launch that IS on disk is still preferred -- that is the whole point of
	# recording one for a multi-file set.
	var good := one_member.duplicate(true)
	good["launch"] = real
	_eq(RommCacheManifest.launch_path(systemid, good),
		dir.path_join(real), "launch/ a launch that exists is used as-is")

	# Ambiguous: several members and no usable launch. Answering with a guess
	# would pick a track out of a multi-disc set, so it answers with nothing and
	# lets the caller resolve by basename instead.
	var many := {"systemid": systemid, "fs_name": "Game.zip",
		"members": [{"path": real}, {"path": "Other.bs"}]}
	_eq(RommCacheManifest.launch_path(systemid, many),
		"", "launch/ an ambiguous group names nothing rather than guessing")

	# Nothing on disk at all.
	var missing := {"systemid": systemid, "fs_name": "Gone.zip",
		"members": [{"path": "Gone.bs"}]}
	_eq(RommCacheManifest.launch_path(systemid, missing),
		"", "launch/ a group whose file is gone names nothing")

	DirAccess.remove_absolute(dir.path_join(real))
	DirAccess.remove_absolute(dir)


## ── hasher/ ─────────────────────────────────────────────────────────────
##
## RomHasher identifies a ROM to ScreenScraper, which accepts md5 or sha1 as
## ALTERNATIVE identifiers -- either alone is enough for a match. So a wrong
## digest does not raise anything: the scrape simply returns no game, and the
## player sees a cartridge with no art and no name and nothing saying why.
##
## Checked against the published vectors for "abc" rather than against whatever
## this code happens to produce, which is the only way the check can fail if the
## hashing is wrong.
func _test_rom_hasher() -> void:
	var dir := OS.get_user_data_dir().path_join("__romhasher_selftest")
	DirAccess.make_dir_recursive_absolute(dir)
	var path: String = dir.path_join("rom.bin")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer("abc".to_ascii_buffer())
	f.close()

	var sums := RomHasher.compute_checksums(path)
	_eq(str(sums.get("md5", "")), "900150983CD24FB0D6963F7D28E17F72",
		"hasher/md5 matches the published vector for abc")
	_eq(str(sums.get("sha1", "")), "A9993E364706816ABA3E25717850C26C9CD0D89D",
		"hasher/sha1 matches the published vector for abc")
	_eq(int(sums.get("size", -1)), 3, "hasher/and the size is the file's own")

	# Uppercase is the contract the docstring states, and ScreenScraper is
	# matched on the string -- a lowercase digest is a different key.
	_eq(str(sums["md5"]), str(sums["md5"]).to_upper(), "hasher/md5 comes back uppercase")
	_eq(str(sums["sha1"]), str(sums["sha1"]).to_upper(), "hasher/sha1 too")

	# An empty ROM still hashes rather than reporting failure: {} means "could not
	# read", and conflating the two would retry a scrape forever on a 0-byte file.
	var empty_path: String = dir.path_join("empty.bin")
	var e := FileAccess.open(empty_path, FileAccess.WRITE)
	e.close()
	var empty_sums := RomHasher.compute_checksums(empty_path)
	_eq(str(empty_sums.get("md5", "")), "D41D8CD98F00B204E9800998ECF8427E",
		"hasher/an empty file hashes to the empty-string digest")
	_eq(int(empty_sums.get("size", -1)), 0, "hasher/with a size of zero")

	# A file that cannot be opened is the one empty-dictionary case.
	_ok(RomHasher.compute_checksums(dir.path_join("nope.bin")).is_empty(),
		"hasher/a missing file yields nothing at all")

	# Larger than one 4 MB read, so the chunk loop runs more than once. A hasher
	# that only ever hashed its first chunk would agree with every case above.
	var big_path: String = dir.path_join("big.bin")
	var b := FileAccess.open(big_path, FileAccess.WRITE)
	var block := PackedByteArray()
	block.resize(1 << 20)
	block.fill(0x5A)
	for i in 5:
		b.store_buffer(block)
	b.close()
	var big := RomHasher.compute_checksums(big_path)
	_eq(int(big.get("size", -1)), 5 << 20, "hasher/a file past one chunk reports its whole size")
	# Cross-checked against Godot's own whole-file digest rather than against
	# anything this code produced. A chunk loop that hashed only its first 4 MB
	# read would satisfy every case above and disagree here.
	_eq(str(big.get("md5", "")), FileAccess.get_md5(big_path).to_upper(),
		"hasher/a multi-chunk file agrees with the engine's own md5")
	_eq(str(sums["md5"]), FileAccess.get_md5(path).to_upper(),
		"hasher/and so does a single-chunk one")

	for leaf in ["rom.bin", "empty.bin", "big.bin"]:
		DirAccess.remove_absolute(dir.path_join(leaf))
	DirAccess.remove_absolute(dir)


# ---------------------------------------------------------------------------
# Save syncs and state uploads run one at a time. Those waiting behind another
# were on no page at all (2026-12-05): each is now on the Activity page as
# queued, cancellable there, and a sync that moved nothing leaves no record.
# Both services are held "busy" so no thread or request ever starts, and
# nothing here writes the real ledgers.
# ---------------------------------------------------------------------------

func _test_sync_activity() -> void:
	var cfg := RommConfig.new()
	cfg.enabled = true
	cfg.base_url = "http://127.0.0.1:1"
	cfg.token = "x"
	cfg.backup_enabled = true

	var saves := RommSaveSync.new()
	saves.config = cfg
	saves._busy = true
	saves._current_key = "fceumm/Running/aaa.srm"
	var path := CoreDownloadManager.default_core_root().path_join("save") 		.path_join("fceumm").path_join("Waiting").path_join("bbb.srm")
	saves.enqueue(path, 7, "fceumm", "bbb", "Waiting Game")
	var key := RommSaveSync.key_for(path)
	var job := Activity.job(RommSaveSync.activity_key(key))
	_eq(int(job.get("state", -1)), ActivityLog.State.QUEUED,
		"sync-activity/a save sync waiting its turn is on the Activity page as queued")
	_ok(str(job.get("title", "")).contains("Waiting Game"), "sync-activity/named by its game",
		str(job.get("title", "")))
	_ok((job.get("cancel", Callable()) as Callable).is_valid(), "sync-activity/and can be cancelled there")
	(job["cancel"] as Callable).call()
	_eq(saves._queue.size(), 0, "sync-activity/its cancel takes it out of the queue")
	_ok(Activity.job(RommSaveSync.activity_key(key)).is_empty(), "sync-activity/and off the page")

	saves.push_card_save("card:X/BASLUS-1", 9, "pcsx_rearmed", "BASLUS-1", "Card Game",
		PackedByteArray([1, 2, 3]))
	_eq(int(Activity.job(RommSaveSync.activity_key("card:X/BASLUS-1")).get("state", -1)),
		ActivityLog.State.QUEUED, "sync-activity/a memory card save waiting is queued too")
	saves.cancel_queued("card:X/BASLUS-1")

	# How a sync that ran ends on the page.
	var ends := {"push": ActivityLog.State.DONE, "pull": ActivityLog.State.DONE,
		"conflict": ActivityLog.State.DONE}
	for action: String in ends:
		var k := "selftest/" + action
		Activity.begin(RommSaveSync.activity_key(k), "sync", "t", {})
		saves._say_done(k, action, true, "")
		_eq(int(Activity.job(RommSaveSync.activity_key(k)).get("state", -1)), ends[action],
			"sync-activity/a %s ends done" % action)
		Activity.dismiss(RommSaveSync.activity_key(k))
	Activity.begin(RommSaveSync.activity_key("selftest/fail"), "sync", "t", {})
	saves._say_done("selftest/fail", "push", false, "Cannot reach RomM")
	var failed := Activity.job(RommSaveSync.activity_key("selftest/fail"))
	_eq(int(failed.get("state", -1)), ActivityLog.State.FAILED, "sync-activity/a failure stays, failed")
	_eq(str(failed.get("detail", "")), "Cannot reach RomM", "sync-activity/saying why")
	Activity.dismiss(RommSaveSync.activity_key("selftest/fail"))
	Activity.begin(RommSaveSync.activity_key("selftest/same"), "sync", "t", {})
	saves._say_done("selftest/same", "nothing", true, "")
	_ok(Activity.job(RommSaveSync.activity_key("selftest/same")).is_empty(),
		"sync-activity/a sync that moved nothing leaves no line")
	saves.free()

	var states := RommStateSync.new()
	states.config = cfg
	states._busy = true
	states._current_key = "running"
	var core := "__state_selftest"
	var state_path := StatePaths.state_path(core, "Queued Game.nes", _STATE_ID)
	DirAccess.make_dir_recursive_absolute(state_path.get_base_dir())
	var f := FileAccess.open(state_path, FileAccess.WRITE)
	f.store_string("x")
	f.close()
	states.enqueue(core, "Queued Game.nes", _STATE_ID, 5)
	var skey := RommStateSync.key_for(state_path)
	var sjob := Activity.job(RommStateSync.activity_key(skey))
	_eq(int(sjob.get("state", -1)), ActivityLog.State.QUEUED,
		"sync-activity/a state upload waiting its turn is on the Activity page as queued")
	_ok(str(sjob.get("title", "")).contains("Queued Game"), "sync-activity/named by its game",
		str(sjob.get("title", "")))
	states.cancel_queued(skey)
	_ok(states._queue.is_empty() and Activity.job(RommStateSync.activity_key(skey)).is_empty(),
		"sync-activity/and its cancel takes it off the queue and the page")
	DirAccess.remove_absolute(state_path)
	DirAccess.remove_absolute(state_path.get_base_dir())
	states.free()
