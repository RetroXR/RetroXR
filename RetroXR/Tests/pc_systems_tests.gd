## pc_systems_tests — the Windows systemids (`win`, `win3x`, `win9x`) and what each one
## spawns, beside `dos` (docs/dev/pc.md).
##
## Windows 3.x came on floppies, Windows 95/98/ME and the generic RomM `win` slug on a
## CD-ROM: that split is what decides whether a ROM of the system spawns a disk or a
## disc, so a table entry missing here is a Windows installer that spawns as the
## wrong object. The ids are also the three things a RomM platform, an ES-DE folder
## and a .info file all have to agree on, and each of those is silent when it does not.
##
## No disk, no core.
##
##   "$godot" --headless --path RetroXR res://Tests/pc_systems_tests.tscn
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 62

const WIN := ["win", "win3x", "win9x"]


func _ready() -> void:
	suite_tag = "pcsys"
	get_tree().create_timer(30.0).timeout.connect(func() -> void:
		push_error("[pcsys] TIMEOUT")
		get_tree().quit(1))

	_group_ids()
	var view := SpawnMenuSpawnView.new()
	view.core_db = CoreInfoDatabase.shared()
	view.core_defaults = CoreDefaults.new()
	for sid in SystemIds.PC_MEDIA:
		view.core_defaults.set_default_core(sid, "scummvm" if sid == "scummvm" else "dosbox_pure")
	view._systems_browser = SystemGridBrowser.new()
	add_child(view._systems_browser)
	view._populate_systems_tab()
	var pcs := view._systems_browser._systems.filter(func(row: Dictionary) -> bool:
		return row.systemid in SystemIds.PC_MEDIA)
	_eq(pcs.map(func(row: Dictionary) -> String: return row.systemid), ["dos", "scummvm"], "grid/one tile for DOS and Windows, and ScummVM's own")
	_eq(pcs.front().name if not pcs.is_empty() else "", "DOS", "grid/the PC's tile is named DOS, as it was")
	_ok(pcs.size() == 2 and str(pcs[1].name).contains("ScummVM"), "grid/and ScummVM's is named for it")
	for sid: String in ["dos", "scummvm"]:
		var rows := SpawnCatalog.items_for(sid)
		_ok(rows.any(func(r: Dictionary) -> bool: return str((r.get("power_row", {}) as Dictionary).get("key", "")) == "cord_c13"), "grid/%s: the card has the PC's power cord" % sid)
		_ok(rows.any(func(r: Dictionary) -> bool: return str(r.get("spawn", "")).begins_with(PcPresets.PREFIX)), "grid/%s: and a built PC" % sid)
	view._systems_browser.queue_free()
	view.free()
	_group_media()
	_group_romm()
	_group_core()

	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


# ── ids/ ──────────────────────────────────────────────────────────────────────

func _group_ids() -> void:
	for sid: String in WIN:
		var info := SystemInfo.for_system(sid)
		_ok(info != null, "ids/%s has a descriptor" % sid)
		_ok(info != null and info.computer, "ids/%s is a computer (a tower, a keyboard and a mouse)" % sid)
		_eq(SystemIds.canonical(sid), sid, "ids/%s is its own canonical id" % sid)
		_ok(not SystemIds.LEGACY.has(sid) and not SystemIds.MERGED.has(sid),
			"ids/%s is neither a legacy nor a merged id" % sid)
	# ES-DE's own folder names read as these systems and the IBM PC folder as DOS.
	_eq(SystemIds.systemid_for_folder("windows"), "win", "ids/ES-DE's windows folder is win")
	_eq(SystemIds.systemid_for_folder("windows3x"), "win3x", "ids/ES-DE's windows3x folder is win3x")
	_eq(SystemIds.systemid_for_folder("windows9x"), "win9x", "ids/ES-DE's windows9x folder is win9x")
	_eq(SystemIds.systemid_for_folder("pc"), "dos", "ids/ES-DE's pc folder is dos")
	_ok(SystemInfo.for_system("windows") == null and SystemInfo.for_system("windows9x") == null,
		"ids/the aliases are not systems of their own")


# ── media/ ────────────────────────────────────────────────────────────────────

func _group_media() -> void:
	for sid: String in SystemIds.PC_MEDIA:
		_eq(SystemIds.hardware_id(sid), "dos", "media/%s uses PC hardware" % sid)
	for sid: String in WIN:
		_eq(MediaForm.kind_for(sid, "boot.flp"), MediaForm.KIND_FLOPPY, "media/%s floppy image" % sid)
	_ok(MediaDimensions.uses_floppy("win3x"), "media/Windows 3.x spawns a floppy")
	_ok(not MediaDimensions.is_disc_system("win3x"), "media/Windows 3.x is not a disc")
	_ok(not MediaDimensions.uses_floppy_525("win3x"), "media/and it is the 3.5-inch one")
	for sid: String in ["win", "win9x"]:
		_ok(MediaDimensions.is_disc_system(sid), "media/%s spawns a CD" % sid)
		_ok(not MediaDimensions.uses_floppy(sid), "media/%s is not a floppy" % sid)
		_eq(MediaDimensions.disc_diameter(sid), 0.12, "media/%s's CD is 12 cm" % sid)
	# DOS keeps its floppies: nothing about the Windows ids may move it.
	_ok(MediaDimensions.uses_floppy("dos") and not MediaDimensions.is_disc_system("dos"),
		"media/DOS is still a 3.5-inch floppy system")
	for sid: String in WIN:
		_ok(SystemModelRegistry.has_any_model(sid), "media/%s has the tower for a model" % sid)


# ── romm/ ─────────────────────────────────────────────────────────────────────

func _group_romm() -> void:
	for sid: String in WIN:
		_eq(RommPlatforms.systemid_for({"slug": sid, "fs_slug": sid}), sid,
			"romm/the %s platform maps to %s" % [sid, sid])
	_eq(RommPlatforms.systemid_for({"slug": "win9x", "fs_slug": "windows9x"}), "win9x",
		"romm/a folder named after ES-DE's windows9x is still win9x")
	_eq(RommPlatforms.systemid_for({"slug": "dos", "fs_slug": "dos"}), "dos", "romm/dos is unchanged")
	_eq(RommPlatforms.systemid_for({"slug": "pc", "fs_slug": "pc"}), "dos", "romm/pc is still dos")
	_ok(not RaConsoles.is_supported("win9x"), "romm/RetroAchievements has no Windows console")


# ── core/ ─────────────────────────────────────────────────────────────────────

func _group_core() -> void:
	var db := CoreInfoDatabase.shared()
	for sid: String in WIN:
		_ok(db.is_secondary_systemid(sid), "core/%s is a secondary systemid of dosbox_pure" % sid)
		var names: Array[String] = []
		for entry: Dictionary in db.get_by_systemid(sid):
			names.append(str(entry.get("core_name", "")))
		_ok(names.has("dosbox_pure"), "core/dosbox_pure plays %s" % sid, str(names))
		_eq(CoreRecommendations.core_for(sid), "dosbox_pure", "core/%s is recommended dosbox_pure" % sid)
	_eq(CoreRecommendations.core_for("dos"), "dosbox_pure", "core/dos still is")
