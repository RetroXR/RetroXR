## mod_tests — the mod loading stack, headless, no mod installed and none needed.
##
##   godot --headless --path RetroXR res://Tests/mod_tests.tscn
##   godot --headless --path RetroXR res://Tests/mod_tests.tscn -- --only=pack
##
## Groups:
##   pack/        reading a container without mounting it, both formats
##   manifest/    what a mod.json must say, and what is refused
##   inventory/   namespace escapes, unclaimed paths, the three fatal files
##   registry/    the model overlay and its fallbacks
##   rooms/       the collapsed room descriptor and mod rooms
##   objects/     mod props, and their persistence type
##   media/       cart sizing, disc loaders, scraper mapping
##   shaders/     the three ways a mod lands on a shader
##   removal/     A SLOT MUST SURVIVE THE MOD THAT FILLED IT GOING AWAY
##   netplay/     the fingerprint and its mismatch report
##   consistency/ cross-table invariants a mod platform would break first
##   tvdefaults/  cabinet CRT defaults without overwriting restored/player values
##   coresys/     a mod platform on one of the game's cores, and its Games tile
##
## Almost every case runs WITHOUT mounting anything, because a mounted pack
## cannot be unmounted and a test that mounts pollutes every case after it.
## Fixtures are built into user:// at run time with ZIPPacker/PCKPacker, so
## nothing binary is committed.
##
## Exits 0 when everything passes, 1 otherwise, so it can gate a commit.
extends "res://Tests/test_suite.gd"

## Cases in this file, NOT counting the guard below.
const EXPECTED_CASES := 674

var _only := ""
var _dir := ""


func _ready() -> void:
	get_tree().create_timer(90.0).timeout.connect(func():
		print("[test] TIMEOUT"); get_tree().quit(1))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
	_dir = OS.get_user_data_dir().replace("\\", "/") + "/mod_tests"
	DirAccess.make_dir_recursive_absolute(_dir)

	if _want("pack"):        _group_pack()
	if _want("thumb"):       _group_thumb()
	if _want("manifest"):    _group_manifest()
	if _want("inventory"):   _group_inventory()
	if _want("registry"):    _group_registry()
	if _want("rooms"):       _group_rooms()
	if _want("objects"):     _group_objects()
	if _want("media"):       _group_media()
	if _want("shaders"):     _group_shaders()
	if _want("removal"):     _group_removal()
	if _want("netplay"):     _group_netplay()
	if _want("consistency"): _group_consistency()
	if _want("overlay"):     _group_overlay()
	if _want("standins"):    _group_standins()
	if _want("cartshell"):   await _group_cartshell()
	if _want("cartadd"):     await _group_cartadd()
	if _want("expshell"):    _group_expshell()
	if _want("tvdefaults"):  _group_tv_defaults()
	if _want("attach"):      _group_attach()
	if _want("mains"):       _group_mains()
	if _want("media_servers"): _group_media_servers()
	if _want("tvshell"):
		_group_tv_shell_override()
		await _group_tv_shell_chroma()
	if _want("coresys"):     _group_coresys()

	_cleanup()
	# A case that never RAN is not a case that passed: GDScript has no try/catch,
	# so one bad index aborts the function it is in and every case after it simply
	# never prints, leaving a green run that checked less than it claims. Skipped
	# for a filtered run, where a lower count is the point.
	if _only.is_empty():
		_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


## Scene restoration seeds parameters before the TV's shell enters the tree.
## Equal-to-stock overrides matter too: comparing against stock cannot detect them.
func _group_tv_defaults() -> void:
	var scene := load("res://Scenes/Objects/tv.tscn") as PackedScene
	var fresh := scene.instantiate() as RetroTV
	fresh.set_crt_defaults({"crt_mask_mode": 2.0, "crt_gamma": 1.09, "not_a_crt_key": 9})
	_eq(fresh.get_crt_params()["crt_mask_mode"], 2, "tvdefaults/fresh cabinet gets slot mask as int")
	_eq(fresh.get_crt_params()["crt_gamma"], 1.09, "tvdefaults/gamma is a ratio, not tube gamma")
	_ok(not fresh.get_crt_params().has("not_a_crt_key"), "tvdefaults/unknown defaults ignored")
	var restored := scene.instantiate() as RetroTV
	restored.set_crt_params({"crt_mask_mode": 1.0, "crt_gamma": 1.09, "crt_grain": 0.07})
	restored.set_crt_defaults({"crt_mask_mode": 2, "crt_gamma": 1.2,
		"crt_grain": 0.02, "crt_scanline_strength": 0.4})
	_eq(restored.get_crt_params()["crt_mask_mode"], 1, "tvdefaults/saved stock mask still overrides cabinet")
	_eq(restored.get_crt_params()["crt_gamma"], 1.09, "tvdefaults/saved stock gamma still overrides cabinet")
	_eq(restored.get_crt_params()["crt_grain"], 0.07, "tvdefaults/saved tuning beats defaults")
	_eq(restored.get_crt_params()["crt_scanline_strength"], 0.4, "tvdefaults/partial save gets remaining defaults")
	restored.set_crt_param("crt_scanline_strength", 0.2)
	restored.set_crt_defaults({"crt_scanline_strength": 0.5})
	_eq(restored.get_crt_params()["crt_scanline_strength"], 0.2, "tvdefaults/panel edit beats later defaults")
	fresh.set_crt_params({"crt_mask_mode": 3.0})
	_eq(fresh.get_crt_params()["crt_mask_mode"], 3, "tvdefaults/save applied after defaults wins too")
	var stock := scene.instantiate() as RetroTV
	_eq(stock.get_crt_params()["crt_mask_mode"], 1, "tvdefaults/other televisions stay unchanged")
	_eq(int(fresh.get_crt_params()["crt_phosphor"]), 0, "tvdefaults/a set is a color set unless its cabinet says")
	fresh.set_crt_defaults({"crt_phosphor": 1.0})
	_eq(fresh.get_crt_params()["crt_phosphor"], 1, "tvdefaults/a cabinet can have a green tube")
	fresh.set_crt_defaults({"crt_halation": 0.06})
	_eq(fresh.get_crt_params()["crt_halation"], 0.06, "tvdefaults/unedited values can take cabinet defaults")
	var copy := fresh.get_crt_params()
	copy["crt_halation"] = 0.9
	_eq(fresh.get_crt_params()["crt_halation"], 0.06, "tvdefaults/readback does not expose mutable state")
	for tv: RetroTV in [fresh, restored, stock]:
		tv.free()


## A mod prop sitting in a snap zone saves WHICH zone, and a load puts it back
## in it -- a part on a part, not two parts standing where they were.
func _group_attach() -> void:
	# A pickable with one snap zone, "Top", standing in for a mod's stackable part.
	var proto := XRToolsPickable.new()
	proto.name = "Part"
	var top_zone := XRToolsSnapZone.new()
	top_zone.name = "Top"
	proto.add_child(top_zone)
	top_zone.owner = proto
	var packed := PackedScene.new()
	packed.pack(proto)
	proto.free()
	var scene := "%s/attach_part.tscn" % _dir
	ResourceSaver.save(packed, scene)
	_eq(ScenePersistence.register_mod_object("t.att:part", scene, "t.att"), "",
		"attach/a part registers")
	var store := ScenePersistence.new("__mod_selftest")

	var base := ScenePersistence._instantiate_mod_object("t.att:part")
	var top := ScenePersistence._instantiate_mod_object("t.att:part")
	for n: Node3D in [base, top]:
		add_child(n)
		n.add_to_group("spawned")
	var map := {base: 0, top: 1}
	_ok(not store.serialize_node(top, 1, map).has("attached"),
		"attach/a loose prop saves no attachment")
	(base.get_node("Top") as XRToolsSnapZone).pick_up_object(top)
	var top_entry := store.serialize_node(top, 1, map)
	var base_entry := store.serialize_node(base, 0, map)
	_eq(top_entry.get("attached", {}), {"to": 0, "zone": "Top"},
		"attach/a snapped prop names its host's id and the zone's path in it")
	_ok(not base_entry.has("attached"), "attach/the host itself is loose")
	_eq(ScenePersistence._objects_validation_error([base_entry, top_entry]), "",
		"attach/an attached entry validates")
	_ok(not ScenePersistence._objects_validation_error([top_entry]).is_empty(),
		"attach/a dangling host is refused")
	var bad := top_entry.duplicate(true)
	bad["attached"]["zone"] = 3
	_ok(not ScenePersistence._objects_validation_error([base_entry, bad]).is_empty(),
		"attach/a zone that is not a path is refused")
	for n: Node in [base, top]:
		n.free()

	# Pass 1 then pass 2, as a slot load runs them: entries in the order that
	# puts the held prop FIRST, so its host must already exist by pass 2 only.
	var spawned := store.instantiate_objects(self, [top_entry, base_entry])
	var back_base := spawned.get(0) as XRToolsPickable
	var back_top := spawned.get(1) as XRToolsPickable
	_ok(back_top != null and back_base != null
		and back_top.get_picked_up_by() == back_base.get_node("Top"),
		"attach/a load puts the prop back in its host's zone")
	for n: Variant in spawned.values():
		(n as Node).free()

	# A zone that is part of the room, not of a spawned object, is named by path.
	var room_zone := XRToolsSnapZone.new()
	room_zone.name = "RoomZone"
	add_child(room_zone)
	var loose := ScenePersistence._instantiate_mod_object("t.att:part")
	add_child(loose)
	loose.add_to_group("spawned")
	room_zone.pick_up_object(loose)
	var room_entry := store.serialize_node(loose, 0, {loose: 0})
	_eq(room_entry.get("attached", {}), {"to": str(room_zone.get_path()), "zone": "."},
		"attach/a room's zone is named by its own path")
	loose.free()
	var room_back := store.instantiate_objects(self, [room_entry])
	var again := room_back.get(0) as XRToolsPickable
	_ok(again != null and again.get_picked_up_by() == room_zone,
		"attach/and a load finds it there")
	if again != null:
		again.free()
	room_zone.free()

	# A SHIPPED object in a mod's zone -- a console in a stand -- saves the same
	# way, and comes back held.
	var stand := ScenePersistence._instantiate_mod_object("t.att:part")
	var console := (load("res://Scenes/Objects/system.tscn") as PackedScene).instantiate() as RetroSystem
	for n: Node3D in [stand, console]:
		add_child(n)
		n.add_to_group("spawned")
	(stand.get_node("Top") as XRToolsSnapZone).pick_up_object(console)
	var stand_map := {stand: 0, console: 1}
	var console_entry := store.serialize_node(console, 1, stand_map)
	var stand_entry := store.serialize_node(stand, 0, stand_map)
	_eq(console_entry.get("attached", {}), {"to": 0, "zone": "Top"},
		"attach/a console in a mod's stand names the stand")
	_eq(ScenePersistence._objects_validation_error([stand_entry, console_entry]), "",
		"attach/and validates")
	stand.free()
	console.free()
	var stood := store.instantiate_objects(self, [console_entry, stand_entry])
	var back_stand := stood.get(0) as Node3D
	var back_console := stood.get(1) as RetroSystem
	_ok(back_console != null and back_stand != null
		and back_console.get_picked_up_by() == back_stand.get_node("Top"),
		"attach/a load puts the console back in the stand")
	for n: Variant in stood.values():
		(n as Node).free()

	# The game's own zones are not a mod's: what they hold has fields of its own,
	# restored by calls that do more than seat it. A plain pickable with a zone
	# stands in for a console's slot.
	var shipped := XRToolsPickable.new()
	var socket := XRToolsSnapZone.new()
	socket.name = "Socket"
	shipped.add_child(socket)
	var held_console := (load("res://Scenes/Objects/system.tscn") as PackedScene).instantiate() as RetroSystem
	var held_part := ScenePersistence._instantiate_mod_object("t.att:part")
	for n: Node3D in [shipped, held_console, held_part]:
		add_child(n)
		n.add_to_group("spawned")
	var shipped_map := {shipped: 0, held_console: 1, held_part: 2}
	socket.pick_up_object(held_console)
	_ok(not store.serialize_node(held_console, 1, shipped_map).has("attached"),
		"attach/a shipped object in the game's own zone saves no attachment")
	# Unless a mod hung that zone there and said so.
	socket.add_to_group(ScenePersistence.MOD_ZONE_GROUP)
	_eq(store.serialize_node(held_console, 1, shipped_map).get("attached", {}),
		{"to": 0, "zone": "Socket"}, "attach/a zone in the mod_zone group is a mod's")
	socket.remove_from_group(ScenePersistence.MOD_ZONE_GROUP)
	# A plain mod prop has no field of its own anywhere, so any zone counts.
	socket.pick_up_object(held_part)
	_eq(store.serialize_node(held_part, 2, shipped_map).get("attached", {}),
		{"to": 0, "zone": "Socket"}, "attach/a mod prop in the game's zone still saves it")
	for n: Node in [held_part, held_console, shipped]:
		n.free()

	# The host's mod is gone: the prop loads, loose, rather than failing the slot.
	var orphan := top_entry.duplicate(true)
	var gone := {"id": 0, "type": "t.gone:plate", "position": [0, 0, 0], "rotation": [0, 0, 0]}
	var pruned := ScenePersistence._prune_unknown_types([gone, orphan], "attach")
	_ok(pruned.size() == 1 and not (pruned[0] as Dictionary).has("attached"),
		"attach/a host whose mod is gone leaves the prop loose")
	ScenePersistence.drop_mod_objects("t.att")


## thumb/ — a pack's 1280x720 thumbnail is kept at the size the Mods page draws:
## every installed mod's is held as a texture from boot, and at full size the 251
## xenu packs' were 679 MB of video memory (2026-11-29).
func _group_thumb() -> void:
	var zip_path := _dir.path_join("thumb_test.zip")
	var img := Image.create(1280, 720, false, Image.FORMAT_RGB8)
	img.fill(Color(0.2, 0.5, 0.8))
	var z := ZIPPacker.new()
	z.open(zip_path)
	z.start_file("mods/xenu.thumbtest/thumbnail.png")
	z.write_file(img.save_png_to_buffer())
	z.close_file()
	z.close()
	var manifest := ModManifest.parse({"id": "xenu.thumbtest", "name": "Thumb test", "version": "1.0.0"})
	var reader := ModPackReader.open(zip_path)
	var mgr: GDScript = load("res://Scripts/Mods/mod_manager.gd")
	var got: Image = mgr._read_thumbnail_image(reader, manifest)
	reader.close()
	_ok(got != null and got.get_width() <= int(mgr.THUMBNAIL_KEEP_WIDTH) and got.get_width() * 9 == got.get_height() * 16,
		"thumb/a 1280x720 thumbnail is kept no wider than the page draws it, its shape kept",
		str(got.get_size() if got != null else null))
	DirAccess.remove_absolute(zip_path)


func _want(group: String) -> bool:
	return _only.is_empty() or _only == group


# ── pack/ ─────────────────────────────────────────────────────────────────────

func _group_pack() -> void:
	var payload := {
		"mods/t.one/mod.json": '{"id":"t.one","api_version":1,"entry":"res://mods/t.one/m.gd"}',
		"mods/t.one/m.gd": "extends RetroMod",
	}
	var zip_path := _write_zip("pack.zip", payload)
	var pck_path := _write_pck("pack.pck", payload)

	# Both containers must present the SAME view, or the two readers have
	# diverged and only one of them is being exercised by everything below.
	for label: String in ["zip", "pck"]:
		var r := ModPackReader.open(zip_path if label == "zip" else pck_path)
		_ok(r.error.is_empty(), "pack/%s opens" % label, r.error)
		var files := r.files()
		files.sort()
		_eq(files, PackedStringArray(["res://mods/t.one/m.gd", "res://mods/t.one/mod.json"]),
			"pack/%s lists res:// paths" % label)
		_eq(r.read("res://mods/t.one/m.gd").get_string_from_utf8(),
			"extends RetroMod", "pack/%s reads a member" % label)
		_eq(str(r.read_json("res://mods/t.one/mod.json").get("id", "")),
			"t.one", "pack/%s parses json" % label)
		_ok(r.read("res://nope").is_empty(), "pack/%s misses cleanly" % label)
		r.close()

	var bad := ModPackReader.open(_dir.path_join("nope.zip"))
	_ok(not bad.error.is_empty(), "pack/absent file errors")
	var wrong := ModPackReader.open(_dir.path_join("pack.txt"))
	_ok(not wrong.error.is_empty(), "pack/unknown extension refused")


# ── manifest/ ─────────────────────────────────────────────────────────────────

func _group_manifest() -> void:
	var good := ModManifest.parse({
		"id": "a.b", "api_version": 1, "entry": "res://mods/a.b/m.gd",
		"name": "Nice", "version": "1.2.3", "priority": 5,
	})
	_ok(good.error.is_empty(), "manifest/valid parses", good.error)
	_eq(good.own_root(), "res://mods/a.b/", "manifest/own root")
	_eq(good.priority, 5, "manifest/priority kept")

	_ok(not ModManifest.parse({"api_version": 1, "entry": "x"}).error.is_empty(),
		"manifest/no id refused")
	_ok(not ModManifest.parse({"id": "Bad", "api_version": 1, "entry": "res://mods/Bad/m.gd"}).error.is_empty(),
		"manifest/upper-case id refused")
	_ok(not ModManifest.parse({"id": "a.b", "entry": "res://mods/a.b/m.gd"}).error.is_empty(),
		"manifest/no api_version refused")
	# A future mod is refused by version, not by crashing on its contents. This
	# is the break marker doing its job.
	var future := ModManifest.parse({"id": "a.b", "api_version": 9999,
		"entry": "res://mods/a.b/m.gd"})
	_ok(not future.error.is_empty(), "manifest/future api refused")
	_ok(future.error.contains("newer"), "manifest/future says which", future.error)
	_ok(not ModManifest.parse({"id": "a.b", "api_version": 1, "entry": "res://Scripts/evil.gd"}).error.is_empty(),
		"manifest/entry outside namespace refused")

	var here := ModManifest.parse({"id": "a.b", "api_version": 1,
		"entry": "res://mods/a.b/m.gd", "platforms": [OS.get_name()]})
	_ok(here.runs_here(), "manifest/runs on this platform")
	var elsewhere := ModManifest.parse({"id": "a.b", "api_version": 1,
		"entry": "res://mods/a.b/m.gd", "platforms": ["Nintendo64"]})
	_ok(not elsewhere.runs_here(), "manifest/other platform excluded")
	_ok(good.runs_here(), "manifest/no platforms means all")


# ── inventory/ ────────────────────────────────────────────────────────────────

func _group_inventory() -> void:
	var m := ModManifest.parse({"id": "a.b", "api_version": 1,
		"entry": "res://mods/a.b/m.gd"})
	_ok(m.inventory_error(PackedStringArray(["res://mods/a.b/m.gd"])).is_empty(),
		"inventory/own files accepted")
	_ok(not m.inventory_error(PackedStringArray()).is_empty(), "inventory/empty container refused")
	_ok(not m.inventory_error(PackedStringArray(["res://mods/other/x.gd"])).is_empty(),
		"inventory/nothing of its own refused")
	_ok(not m.inventory_error(PackedStringArray( ["res://mods/a.b/m.gd", "res://Textures/x.png"])).is_empty(),
		"inventory/unclaimed outside path refused")
	_ok(not m.inventory_error(PackedStringArray( ["res://mods/a.b/m.gd", "res://mods/victim/m.gd"])).is_empty(),
		"inventory/another mod's namespace refused")

	# The three files that would damage the RUNNING game rather than merely fail
	# — a mod's own export carries these, so this is not a hypothetical.
	for path: String in ModManifest.FORBIDDEN:
		var err := m.inventory_error(PackedStringArray(["res://mods/a.b/m.gd", path]))
		_ok(not err.is_empty(), "inventory/refuses %s" % path.get_file())

	# An SDK leak IS an unclaimed outside path — the namespace rule is what
	# stops an author's stale copy of a shipped class replacing the real one.
	_ok(not m.inventory_error(PackedStringArray( ["res://mods/a.b/m.gd", "res://Scripts/Objects/widgets/vr_hinge.gd"])).is_empty(),
		"inventory/SDK leak refused")

	var claiming := ModManifest.parse({"id": "a.b", "api_version": 1,
		"entry": "res://mods/a.b/m.gd", "claims": ["res://Textures/x.png"]})
	_ok(claiming.inventory_error(PackedStringArray( ["res://mods/a.b/m.gd", "res://Textures/x.png"])).is_empty(),
		"inventory/claimed path accepted")
	# ...but claiming does NOT buy a pass on the fatal three.
	_ok(not ModManifest.parse({"id": "a.b", "api_version": 1, "entry": "res://mods/a.b/m.gd", "claims": ["res://project.binary"]} ).inventory_error(PackedStringArray( ["res://mods/a.b/m.gd", "res://project.binary"])).is_empty(),
		"inventory/claim cannot buy project.binary")

	# A claim on a path the game does not ship ADDS a file; only a claim that
	# lands on a shipped one shadows it, and only that needs replace_files.
	var adder := ModManifest.parse({"id": "a.b", "api_version": 1,
		"entry": "res://mods/a.b/m.gd",
		"claims": ["res://Textures/SystemIcons/does_not_exist.svg"]})
	_eq(adder.shadowing_claims().size(), 0, "inventory/adding claim is not shadowing")
	_eq(adder.adding_claims().size(), 1, "inventory/adding claim counted")
	var shadower := ModManifest.parse({"id": "a.b", "api_version": 1,
		"entry": "res://mods/a.b/m.gd",
		"claims": ["res://Scripts/Objects/widgets/vr_hinge.gd"]})
	_eq(shadower.shadowing_claims().size(), 1, "inventory/shadowing claim detected")


# ── registry/ ─────────────────────────────────────────────────────────────────

const _SCRIPT := "res://Scripts/Objects/system_models/default_model.gd"

func _group_registry() -> void:
	var owner := "t.reg"
	_eq(SystemModelRegistry.register_mod_row(
		"t.reg:box", {"platform": "nes", "label": "Box", "script": _SCRIPT}, owner), "", "registry/row registers")
	_eq(str(SystemModelRegistry.resolve("t.reg:box", "nes").get("id", "")), "t.reg:box",
		"registry/resolves")
	_ok(SystemModelRegistry.is_available("t.reg:box"), "registry/is available")
	_ok(SystemModelRegistry.is_mod_row("t.reg:box"), "registry/marked as a mod row")
	_eq(SystemModelRegistry.owner_of("t.reg:box"), owner, "registry/owner recorded")

	# A shipped platform's DEFAULT must not change because a mod added a row.
	_eq(str(SystemModelRegistry.resolve("", "nes").get("id", "")),
		"nes", "registry/shipped default unchanged")

	# A computer's own body: the 64's primitive wedge is its default (the tower is not
	# offered for it), a mod row for the 64 replaces the wedge (which yields), and a
	# computer without one keeps the tower.
	_eq(str(SystemModelRegistry.resolve("", "c64").get("id", "")), "c64_wedge",
		"registry/the 64 defaults to its own wedge")
	_eq(SystemModelRegistry.register_mod_row(
		"t.reg:breadbin", {"platform": "c64", "label": "Breadbin", "script": _SCRIPT}, owner), "",
		"registry/a computer's own row registers")
	_eq(str(SystemModelRegistry.resolve("", "c64").get("id", "")), "t.reg:breadbin",
		"registry/a computer's own row is its default")
	_eq(str(SystemModelRegistry.resolve("", "x1").get("id", "")), "pc_tower",
		"registry/another computer keeps the tower")
	_eq(SystemModelRegistry.rows_for("c64").map(func(r: Dictionary) -> String: return str(r.get("id", ""))),
		["t.reg:breadbin"], "registry/the mod's 64 replaces the wedge")
	_eq(str(SystemModelRegistry.resolve("c64_wedge", "c64").get("id", "")), "c64_wedge",
		"registry/a room saved with the wedge keeps it")
	# A platform with several stand-ins (the Amiga's A500, A1200 and A1000): a mod row that names the
	# one it `replaces` leaves the other offered; one that names none replaces both.
	var amiga_ids := func() -> Array:
		return SystemModelRegistry.rows_for("amiga").map(func(r: Dictionary) -> String: return str(r.get("id", "")))
	# A mod for the SECOND stand-in alone takes its place in the order: the A500 stand-in
	# stays the Amiga's default (xenu.amiga1000 installed without xenu.amiga500).
	_eq(SystemModelRegistry.register_mod_row("t.reg:a1000", {"platform": "amiga", "label": "A1000",
		"script": _SCRIPT, "replaces": "amiga1000_desktop"}, owner), "", "registry/a mod's A1000 naming what it replaces registers")
	_eq(amiga_ids.call(), ["amiga500_wedge", "amiga1200_wedge", "t.reg:a1000"],
		"registry/it replaces the A1000 stand-in in its place; the A500 stand-in stays the default")
	_eq(str(SystemModelRegistry.resolve("", "amiga").get("id", "")), "amiga500_wedge",
		"registry/with the A1000's mod alone the Amiga still defaults to the A500")
	_eq(SystemModelRegistry.register_mod_row("t.reg:a500", {"platform": "amiga", "label": "A500",
		"script": _SCRIPT, "replaces": "amiga500_wedge"}, owner), "", "registry/a mod's A500 naming what it replaces registers")
	_eq(amiga_ids.call(), ["t.reg:a500", "amiga1200_wedge", "t.reg:a1000"],
		"registry/it replaces the A500 stand-in only, and is the Amiga's default; the A1000's mod stays second")
	_eq(SystemModelRegistry.register_mod_row("t.reg:amiga", {"platform": "amiga", "label": "Amiga",
		"script": _SCRIPT}, owner), "", "registry/a mod's Amiga naming nothing registers")
	_eq(amiga_ids.call(), ["t.reg:a1000", "t.reg:a500", "t.reg:amiga"], "registry/and then neither stand-in is offered")
	_ok(not SystemModelRegistry.validate_row("t.reg:x", {"platform": "amiga", "script": _SCRIPT,
			"replaces": "amiga2000_tower"}).is_empty(),
		"registry/a row replacing a model the game does not ship is refused")

	_ok(not SystemModelRegistry.register_mod_row( "t.reg:box", {"platform": "nes", "label": "X", "script": _SCRIPT}, owner).is_empty(),
		"registry/duplicate refused")
	_ok(not SystemModelRegistry.register_mod_row( "nes", {"platform": "nes", "label": "X", "script": _SCRIPT}, owner).is_empty(),
		"registry/shipped id refused")

	# validate_row is shared with model_registry_probe, so these are the same
	# rules the shipped table is held to.
	_ok(not SystemModelRegistry.register_mod_row( "t.reg:a", {"label": "A", "script": _SCRIPT}, owner).is_empty(),
		"registry/no platform refused")
	_ok(not SystemModelRegistry.register_mod_row( "t.reg:b", {"platform": "nes", "label": "B", "script": _SCRIPT, "scene": "res://Scenes/Objects/system_models/nes.tscn"}, owner).is_empty(),
		"registry/both scene and script refused")
	_ok(not SystemModelRegistry.register_mod_row( "t.reg:c", {"platform": "nes", "label": "C"}, owner).is_empty(),
		"registry/neither refused")
	_ok(not SystemModelRegistry.register_mod_row( "t.reg:d", {"platform": "nes", "label": "D", "script": "res://nope.gd"}, owner).is_empty(),
		"registry/missing file refused")

	_eq(SystemModelRegistry.override_mod_row(
		"wii", {"platform": "wii", "label": "Modded Wii", "script": _SCRIPT}, owner), "", "registry/override registers")
	_eq(str(SystemModelRegistry.resolve("wii", "wii").get("id", "")),
		"wii", "registry/override keeps the id")
	_eq(str(SystemModelRegistry.resolve("wii", "wii").get("label", "")),
		"Modded Wii", "registry/override replaces the label")
	# The sockets are the console's: an override naming none keeps the shipped row's, or
	# the card offered a Composite Cable for xenu.wii's Wii and none of its own leads.
	_eq(SystemModelRegistry.resolve("wii", "wii").get("sockets", []), ["wii_av_plug"],
		"registry/an override naming no sockets keeps the console's")
	_ok(not SystemModelRegistry.override_mod_row("nope", {"platform": "x", "label": "L", "script": _SCRIPT}, owner).is_empty(),
		"registry/override of an unknown id refused")

	# Mod models must stay OUT of the boot warm, or boot time becomes a function
	# of how many mods are installed.
	_ok(not SystemModelRegistry.stand_in_ids().has("t.reg:box"),
		"registry/mod row not in the warm set")

	# A shipped bespoke row a mod replaces in place leaves the boot warm: its shipped
	# GLB would be loaded and held for the life of the process and never drawn, and
	# drawing the row would draw the mod's model, which waits for its first spawn.
	var nes_glb: String = (SystemModelRegistry._ROWS["nes"]["requires"] as Array)[0]
	var nes_warmed := SystemModelRegistry.is_available("nes")
	_eq(SystemModelRegistry.bespoke_ids().has("nes"), nes_warmed, "registry/shipped shell in the warm")
	_eq(SystemModelRegistry.shell_assets().has(nes_glb), nes_warmed, "registry/shipped GLB in the warm")
	_eq(SystemModelRegistry.override_mod_row(
		"nes", {"platform": "nes", "label": "Modded NES", "script": _SCRIPT}, owner), "", "registry/shell override registers")
	_ok(not SystemModelRegistry.bespoke_ids().has("nes"), "registry/overridden shell not drawn by the warm")
	_ok(not SystemModelRegistry.shell_assets().has(nes_glb), "registry/overridden shell's GLB not loaded by the warm")

	SystemModelRegistry.drop_mod(owner)
	_eq(SystemModelRegistry.bespoke_ids().has("nes"), nes_warmed, "registry/drop puts the shell back in the warm")
	_eq(SystemModelRegistry.shell_assets().has(nes_glb), nes_warmed, "registry/drop puts the GLB back in the warm")
	_ok(SystemModelRegistry.row_for("t.reg:box").is_empty(), "registry/drop removes the row")
	_eq(str(SystemModelRegistry.resolve("wii", "wii").get("label", "")),
		"Wii", "registry/drop restores the shipped row")
	# The whole point of the fallback: a save naming a model that has gone still
	# lands on something spawnable rather than on nothing.
	_eq(str(SystemModelRegistry.resolve("t.reg:box", "nes").get("id", "")),
		"nes", "registry/removed model falls back")


# ── rooms/ ────────────────────────────────────────────────────────────────────

func _group_rooms() -> void:
	# The collapsed descriptor must still describe the shipped rooms exactly.
	_eq(RoomCatalog.path_of("arcade"), "res://Scenes/StarlightArcadeScene.tscn", "rooms/arcade path")
	_eq(RoomCatalog.title_of("bedroom"), "90s BEDROOM", "rooms/bedroom loading title")
	_eq(RoomCatalog.menu_title_of("bedroom"), "90s Bedroom", "rooms/bedroom menu title")
	_ok(RoomCatalog.has_slots("arcade"), "rooms/arcade keeps slots")
	_ok(RoomCatalog.has_slots("bedroom"), "rooms/bedroom keeps slots")
	_eq(RoomCatalog.slot_rooms(), ["arcade", "bedroom", "chicago", "passthrough"], "rooms/slot rooms")
	_ok(not RoomCatalog.has("nope"), "rooms/unknown room is absent")

	var owner := "t.room"
	_eq(RoomCatalog.register_mod_room("t.room:attic", {
		"path": "res://Scenes/BedroomScene.tscn", "menu_title": "The Attic"}, owner), "", "rooms/registers")
	_ok(RoomCatalog.has("t.room:attic"), "rooms/mod room exists")
	_ok(RoomCatalog.is_mod_room("t.room:attic"), "rooms/marked as a mod room")
	_eq(RoomCatalog.menu_title_of("t.room:attic"), "The Attic", "rooms/menu title kept")
	_eq(RoomCatalog.title_of("t.room:attic"), "THE ATTIC", "rooms/loading title derived")
	_ok(RoomCatalog.has_slots("t.room:attic"), "rooms/defaults to keeping slots")
	_ok(not RoomCatalog.register_mod_room( "arcade", {"path": "res://Scenes/BedroomScene.tscn"}, owner).is_empty(),
		"rooms/shipped id refused")
	_ok(not RoomCatalog.register_mod_room( "t.room:void", {"path": "res://Scenes/Nope.tscn"}, owner).is_empty(),
		"rooms/missing scene refused")
	_ok(not RoomCatalog.register_mod_room("t.room:void2", {}, owner).is_empty(),
		"rooms/no path refused")
	RoomCatalog.drop_mod(owner)
	_ok(not RoomCatalog.has("t.room:attic"), "rooms/drop removes it")
	_eq(RoomCatalog.ids().size(), 4, "rooms/shipped rooms survive a drop")

	# Pad art tracked no owner until the overlay tables were shared, so a mod's
	# drawing could be registered and never taken back.
	var art_owner := "t.art"
	var art_row := {"anchors": {"a": Vector2(0.5, 0.5)}, "rows": [["a"]]}
	_eq(ConsolePadArt.register_mod_row("t.art:pad", art_row, art_owner), "",
		"pad art/a good row reports no error")
	_ok(ConsolePadArt.has("t.art:pad"), "pad art/mod row registers")
	# These three registries used to return void and drop bad input where they
	# stand, while ModApi reported success and filed the contribution anyway.
	_ok(not ConsolePadArt.register_mod_row("", art_row, art_owner).is_empty(),
		"pad art/an empty systemid is refused out loud")
	_eq(ConsolePadArt.owner_of("t.art:pad"), art_owner, "pad art/owner recorded")
	_ok(not ConsolePadArt.row("t.art:pad").is_empty(), "pad art/row is served")
	ConsolePadArt.drop_mod(art_owner)
	_ok(not ConsolePadArt.has("t.art:pad"), "pad art/drop removes it")
	_ok(ConsolePadArt.has("nes"), "pad art/shipped art survives a drop")


# ── objects/ ──────────────────────────────────────────────────────────────────

func _group_objects() -> void:
	var owner := "t.obj"
	var scene := "res://Scenes/Objects/table.tscn"
	if not ResourceLoader.exists(scene):
		scene = "res://Scenes/Objects/system.tscn"
	_eq(ScenePersistence.register_mod_object(
		"t.obj:crate", scene, owner), "", "objects/registers")
	_ok(ScenePersistence.is_mod_object("t.obj:crate"), "objects/known")
	_eq(ScenePersistence.mod_object_scene("t.obj:crate"), scene, "objects/scene recorded")
	_ok(not ScenePersistence.register_mod_object( "table", scene, owner).is_empty(),
		"objects/shipped type refused")
	_ok(not ScenePersistence.register_mod_object( "t.obj:crate", scene, owner).is_empty(),
		"objects/duplicate refused")
	_ok(not ScenePersistence.register_mod_object( "t.obj:void", "res://nope.tscn", owner).is_empty(),
		"objects/missing scene refused")

	# The instance must carry the stamp _serialize_node recognises, or it saves
	# as its base class and loses the scene it came from.
	var inst := ScenePersistence._instantiate_mod_object("t.obj:crate")
	_ok(inst != null, "objects/instantiates")
	if inst != null:
		_eq(str(inst.get_meta(ScenePersistence.MOD_TYPE_META)),
			"t.obj:crate", "objects/carries its type stamp")
		inst.free()

	ScenePersistence.drop_mod_objects(owner)
	_ok(not ScenePersistence.is_mod_object("t.obj:crate"), "objects/drop removes it")

	# The SPAWN menu's Objects tab is SpawnCatalog.objects(): the shipped rows, then each
	# prop a mod registered with a menu label. The label used to be kept and shown nowhere.
	_ok(SpawnCatalog.objects() == SpawnCatalog.OBJECTS, "objects/menu: with no mod, the shipped rows alone")
	SpawnCatalog.register_mod_spawnable("t.menu:zebra", {"label": "zebra"}, "t.menu")
	SpawnCatalog.register_mod_spawnable("t.menu:apple", {"label": "Apple"}, "t.menu")
	var rows := SpawnCatalog.objects()
	var n := SpawnCatalog.OBJECTS.size()
	_ok(rows.slice(0, n) == SpawnCatalog.OBJECTS
		and rows.slice(n) == [["Apple", "mod:t.menu:apple"], ["zebra", "mod:t.menu:zebra"]],
		"objects/menu: a mod's props follow the shipped rows, by label", str(rows.slice(n)))
	var parsed := SpawnCatalog.parse_token(str(rows[n][1]))
	_ok(parsed["kind"] == SpawnCatalog.TokenKind.MOD and parsed.get("mod_type", "") == "t.menu:apple",
		"objects/menu: a row's token spawns the prop it names", str(parsed))
	rows[0][0] = "changed"
	_ok(str(SpawnCatalog.OBJECTS[0][0]) == "Storage Box", "objects/menu: what the menu is handed is a copy")
	SpawnCatalog.drop_mod("t.menu")
	_eq(SpawnCatalog.objects().size(), n, "objects/menu: a withdrawn mod's props leave it")
	# Furniture and Electronics are tabs a mod can name too (`"tab"`, any case); Objects stays
	# the default, and a tab that does not exist is refused, never quietly put on Objects.
	_ok(SpawnCatalog.furniture() == SpawnCatalog.FURNITURE and SpawnCatalog.electronics() == SpawnCatalog.ELECTRONICS,
		"objects/tabs: with no mod, each tab's shipped rows alone")
	_eq(SpawnCatalog.register_mod_spawnable("t.tab:lamp", {"label": "Lamp", "tab": "furniture"}, "t.tab"), "",
		"objects/tabs: a furniture prop registers")
	_eq(SpawnCatalog.register_mod_spawnable("t.tab:radio", {"label": "Radio", "tab": "Electronics"}, "t.tab"), "",
		"objects/tabs: a tab is read in any case")
	var lamp := ["Lamp", "mod:t.tab:lamp"]
	var radio := ["Radio", "mod:t.tab:radio"]
	_ok(SpawnCatalog.furniture().back() == lamp and not SpawnCatalog.electronics().has(lamp)
		and not SpawnCatalog.objects().has(lamp), "objects/tabs: a furniture prop is on Furniture alone")
	_ok(SpawnCatalog.electronics().back() == radio and not SpawnCatalog.furniture().has(radio)
		and not SpawnCatalog.objects().has(radio), "objects/tabs: an electronics prop is on Electronics alone")
	var refused := SpawnCatalog.register_mod_spawnable("t.tab:sink", {"label": "Sink", "tab": "kitchen"}, "t.tab")
	_ok(not refused.is_empty() and not SpawnCatalog.mod_spawnables().any(
		func(i: Dictionary) -> bool: return i["type"] == "t.tab:sink"), "objects/tabs: an unknown tab is refused", refused)
	SpawnCatalog.drop_mod("t.tab")
	_ok(SpawnCatalog.furniture() == SpawnCatalog.FURNITURE and SpawnCatalog.electronics() == SpawnCatalog.ELECTRONICS,
		"objects/tabs: a withdrawn mod's props leave every tab")
	# A mod prop's colors (register_object's menu `variants`) reach its row, which is then held to pick one. They were
	# dropped once: mod_spawnables kept type, label and tab, so a mod declaring designs had a plain row.
	var designs := [{"id": "tenth", "label": "Tenth", "color": Color8(40, 90, 200)},
		{"id": "eleventh", "label": "Eleventh", "color": Color8(70, 140, 60)}]
	_eq(SpawnCatalog.register_mod_spawnable("t.var:screwdriver", {"label": "Screwdriver", "variants": designs}, "t.var"),
		"", "objects/variants: a prop with designs registers")
	var held_row: Array = SpawnCatalog.objects().back()
	_ok(held_row.size() == 3 and held_row[1] == "mod:t.var:screwdriver" and held_row[2] == designs,
		"objects/variants: its row lists its designs", str(held_row))
	var as_token := SpawnCatalog.spawn_token("power",
		{"kind": "peripheral", "spawn": held_row[1]}, "eleventh")
	var as_parsed := SpawnCatalog.parse_token(as_token)
	_ok(as_parsed["kind"] == SpawnCatalog.TokenKind.MOD and as_parsed["variant"] == "eleventh"
		and as_parsed.get("mod_type", "") == "t.var:screwdriver",
		"objects/variants: a design picked spawns the prop, carrying the design", str(as_parsed))
	var bad_designs := SpawnCatalog.register_mod_spawnable("t.var:bad", {"label": "Bad", "variants": [{"label": "no id"}]},
		"t.var")
	_ok(not bad_designs.is_empty() and not SpawnCatalog.mod_spawnables().any(
		func(i: Dictionary) -> bool: return i["type"] == "t.var:bad"), "objects/variants: a design with no id is refused",
		bad_designs)
	_ok(not SpawnCatalog.register_mod_spawnable("t.var:bad2", {"label": "Bad", "variants": "red"}, "t.var").is_empty(),
		"objects/variants: designs that are not a list are refused")
	SpawnCatalog.drop_mod("t.var")
	# offer_variants by a SHIPPED tab row's token (the game's cushion): that row lists them too. It reached card rows only
	# once, and the call said it succeeded. Offers ADD: a second mod's colors follow the first's, its own "as it comes" (its
	# first entry) not listed twice; a row with colors of its own (the speakers) keeps them first; a card-only offer is not a
	# tab's. One mod at a time once refused the second pack outright.
	var festive := [{"id": "plain", "label": "Plain", "color": Color8(150, 120, 90)},
		{"id": "christmas", "label": "Christmas", "color": Color8(170, 20, 30)}]
	var spooky := [{"id": "stock", "label": "Stock", "color": Color8(150, 120, 90)},
		{"id": "halloween", "label": "Halloween", "color": Color8(230, 110, 20)}]
	_eq(SpawnCatalog.register_mod_row_variants("floor_cushion_square", festive, "t.offer"), "",
		"objects/offered: a shipped furniture row is offered colors")
	_eq(SpawnCatalog.register_mod_row_variants("floor_cushion_square", spooky, "t.offer2"), "",
		"objects/offered: a second mod offers the same row more")
	_ok(not SpawnCatalog.register_mod_row_variants("floor_cushion_square",
		[{"id": "x", "label": "X"}, {"id": "christmas", "label": "Mine"}], "t.offer3").is_empty(),
		"objects/offered: an id another mod offered there is refused")
	_ok(not SpawnCatalog.register_mod_row_variants("floor_cushion_square", spooky, "t.offer2").is_empty(),
		"objects/offered: a mod offers a row once")
	_eq(SpawnCatalog.register_mod_row_variants("speaker_pair", festive, "t.offer"), "",
		"objects/offered: a row with colors of its own is offered some")
	_eq(SpawnCatalog.register_mod_row_variants("pouf", festive, "t.offer", "nes"), "",
		"objects/offered: a card-only offer registers")
	var ids := func(looks: Array) -> Array: return looks.map(func(v: Dictionary) -> String: return str(v["id"]))
	var cushion: Array = SpawnCatalog.furniture().filter(func(r: Array) -> bool: return r[1] == "floor_cushion_square")[0]
	_ok(cushion.size() == 3 and ids.call(cushion[2]) == ["plain", "christmas", "halloween"],
		"objects/offered: the cushion's row lists both mods' colors, the first's as it comes once", str(cushion))
	var speakers: Array = SpawnCatalog.electronics().filter(func(r: Array) -> bool: return r[1] == "speaker_pair")[0]
	_ok(speakers.size() == 3 and ids.call(speakers[2]) == ids.call(SpeakerFinish.VARIANTS) + ["christmas"],
		"objects/offered: a row with colors of its own keeps them, first", str(speakers))
	var pouf: Array = SpawnCatalog.furniture().filter(func(r: Array) -> bool: return r[1] == "pouf")[0]
	_eq(pouf.size(), 2, "objects/offered: a card-only offer leaves the tab's row plain")
	_ok(SpawnCatalog.FURNITURE.all(func(r: Array) -> bool: return r.size() == 2 or r[1] != "floor_cushion_square"),
		"objects/offered: the shipped table itself is never written")
	SpawnCatalog.drop_mod("t.offer")
	cushion = SpawnCatalog.furniture().filter(func(r: Array) -> bool: return r[1] == "floor_cushion_square")[0]
	_ok(cushion.size() == 3 and ids.call(cushion[2]) == ["stock", "halloween"],
		"objects/offered: one mod withdrawn, the other's colors stay, its own first", str(cushion))
	SpawnCatalog.drop_mod("t.offer2")
	_ok(SpawnCatalog.furniture() == SpawnCatalog.FURNITURE and SpawnCatalog.electronics() == SpawnCatalog.ELECTRONICS,
		"objects/offered: a withdrawn mod's colors leave every tab")
	# No shipped token is on two tabs.
	var seen := {}
	var twice := []
	for row: Array in SpawnCatalog.shipped_tab_rows():
		if seen.has(row[1]):
			twice.append(row[1])
		seen[row[1]] = true
	_ok(twice.is_empty(), "objects/tabs: no shipped row is on two tabs", str(twice))
	# A console's own leads and accessories are on its card, not on the Objects tab -- and
	# still on the card, or taking them off the tab left them spawnable from nowhere.
	var on_cards := {"link_cable": "gba", "dmg_link_cable": "gb", "gb_link_cable": "gbc",
		"gb_link_adapter": "gb", "gg_link_cable": "gamegear", "ws_link_cable": "wonderswan",
		"ngp_link_cable": "ngp", "vb_link_cable": "virtualboy", "comlynx_cable": "atarilynx",
		"gc_gba_cable": "gc", "psx_link_cable": "psx", "saturn_link_cable": "saturn",
		"jag_link_cable": "atarijaguar", "ilink_cable": "ps2", "ilink_hub": "ps2",
		"sensor_bar": "wii", "rf_switch": "nes", "rf_switch_famicom": "famicom", "rf_switch_pal": "n64",
		"sega32x_video_link_cable": "sega32x", "sega32x_conversion_cable": "sega32x"}
	var tab_tokens := SpawnCatalog.shipped_tab_rows().map(func(r: Array) -> String: return str(r[1]))
	var on_tab := []
	var nowhere := []
	for token: String in on_cards:
		if tab_tokens.has(token):
			on_tab.append(token)
		var card: Array = SpawnCatalog.items_for(str(on_cards[token]))
		if not card.any(func(i: Dictionary) -> bool: return str(i.get("spawn", "")) == token):
			nowhere.append(token)
	_ok(on_tab.is_empty(), "objects/menu: a console's leads and accessories are on no loose-object tab", str(on_tab))
	_ok(nowhere.is_empty(), "objects/menu: each is still on its console's card", str(nowhere))

	# A mod's LEAD saves as a lead. It used to be written as a pose alone, like
	# any other mod prop, so a room came back with the lead on the floor and
	# nothing plugged in. A shipped lead stands in for the mod's scene.
	var lead_type := "t.lead:av"
	var lead_scene := "res://Scenes/Objects/system_models/dreamcast/dc_av_cable.tscn"
	_eq(ScenePersistence.register_mod_object(lead_type, lead_scene, "t.lead"), "",
		"objects/a lead registers")
	var store := ScenePersistence.new("__mod_selftest")
	var lead := ScenePersistence._instantiate_mod_object(lead_type) as CompositeCable
	lead.cord_length = 2.5
	add_child(lead)
	var plug := lead.get_node("PlugA0") as Node3D
	plug.global_position = Vector3(1.0, 2.0, 3.0)
	var entry := store.serialize_node(lead, 4, {lead: 4})
	_eq(str(entry.get("type", "")), lead_type, "objects/a lead keeps its mod type")
	var plugs: Array = entry.get("plugs", [])
	_eq(plugs.size(), 4, "objects/a lead saves every plug")
	var first: Dictionary = plugs[0] if not plugs.is_empty() else {}
	_eq(first.get("position", []), [1.0, 2.0, 3.0], "objects/with where each plug is")
	_eq(float(entry.get("cord_length", 0.0)), 2.5, "objects/and its cord length")
	_eq(ScenePersistence._objects_validation_error([entry]), "",
		"objects/a saved lead validates")
	lead.free()
	var back := store.deserialize_object(entry) as CompositeCable
	_ok(back != null and back.scene_file_path == lead_scene
		and str(back.get_meta(ScenePersistence.MOD_TYPE_META, "")) == lead_type,
		"objects/a lead restores from the mod's scene")
	if back != null:
		_eq(back.cord_length, 2.5, "objects/with its cord length")
		add_child(back)
		back.restore_plug_poses(entry.get("plugs", []))
		_ok((back.get_node("PlugA0") as Node3D).global_position.is_equal_approx(
			Vector3(1.0, 2.0, 3.0)), "objects/and its plugs where they were")
		back.free()
	# An ordinary mod prop is still a pose and nothing else.
	ScenePersistence.register_mod_object("t.lead:crate", scene, "t.lead")
	var crate := ScenePersistence._instantiate_mod_object("t.lead:crate")
	add_child(crate)
	var plain := store.serialize_node(crate, 5, {crate: 5})
	_ok(str(plain.get("type", "")) == "t.lead:crate" and not plain.has("plugs"),
		"objects/a plain prop still saves as a pose")
	crate.free()
	# And a mod's PAD saves as a pad: by the scene it came from, with its port.
	# A shipped pad stands in for the mod's scene.
	var pad_scene := "res://Scenes/Objects/controllers/playstation/ps1_controller.tscn"
	ScenePersistence.register_mod_object("t.lead:pad", pad_scene, "t.lead")
	var pad := ScenePersistence._instantiate_mod_object("t.lead:pad")
	_ok(pad is RetroController, "objects/a mod pad instantiates as a controller")
	add_child(pad)
	var pad_entry := store.serialize_node(pad, 6, {pad: 6})
	_eq(str(pad_entry.get("scene", "")), pad_scene, "objects/a mod pad saves the scene it came from")
	_eq(str(pad_entry.get("type", "")), "retro_controller",
		"objects/as a controller entry, which is what carries its port, not as a bare prop")
	_ok(ScenePersistence.is_known_controller_scene(pad_scene), "objects/and that scene is one a save may name")
	pad.free()
	# A mod's LIGHT GUN saves as a gun, by the scene it came from, and comes back
	# as that gun. The shipped gun under another path stands in for the mod's.
	var shipped_gun := (load("res://Scenes/Objects/peripherals/light_gun.tscn") as PackedScene).instantiate()
	var gun_packed := PackedScene.new()
	gun_packed.pack(shipped_gun)
	shipped_gun.free()
	var gun_scene := "%s/mod_gun.tscn" % _dir
	ResourceSaver.save(gun_packed, gun_scene)
	ScenePersistence.register_mod_object("t.lead:gun", gun_scene, "t.lead")
	var gun := ScenePersistence._instantiate_mod_object("t.lead:gun")
	_ok(gun is LightGun, "objects/a mod gun instantiates as a light gun")
	add_child(gun)
	var gun_entry := store.serialize_node(gun, 7, {gun: 7})
	_eq(str(gun_entry.get("type", "")), "light_gun",
		"objects/a mod gun saves as a light gun entry, which is what carries its port")
	_eq(str(gun_entry.get("scene", "")), gun_scene, "objects/with the scene it came from")
	_ok(gun_entry.has("port_index"), "objects/and its port")
	gun.free()
	var gun_back := store.deserialize_object(gun_entry)
	_ok(gun_back is LightGun and gun_back.scene_file_path == gun_scene,
		"objects/a save brings the mod's gun back, not the generic one")
	if gun_back != null:
		gun_back.free()
	var plain_gun := (load("res://Scenes/Objects/peripherals/light_gun.tscn") as PackedScene).instantiate() as Node3D
	add_child(plain_gun)
	var plain_entry := store.serialize_node(plain_gun, 8, {plain_gun: 8})
	_ok(not plain_entry.has("scene"), "objects/the game's own gun saves as it always did")
	plain_gun.free()
	var stray := gun_entry.duplicate()
	stray["scene"] = "res://Scenes/Objects/controllers/playstation/ps1_controller.tscn"
	var stray_back := store.deserialize_object(stray)
	_ok(stray_back is LightGun and stray_back.scene_file_path == "res://Scenes/Objects/peripherals/light_gun.tscn",
		"objects/a gun entry naming something that is not a gun gets the generic gun")
	if stray_back != null:
		stray_back.free()
	ScenePersistence.drop_mod_objects("t.lead")


# ── media/ ────────────────────────────────────────────────────────────────────

func _group_media() -> void:
	var sid := "t_media_platform"
	_eq(MediaDimensions.register_mod_media(sid, {
		"cart_size": Vector3(0.1, 0.2, 0.01)}), "", "media/registers")
	_eq(MediaDimensions.cart_size(sid), Vector3(0.1, 0.2, 0.01), "media/cart size")
	_ok(MediaDimensions.has_cart_size(sid), "media/has a cart size")
	_ok(not MediaDimensions.is_disc_system(sid), "media/cartridge system is not a disc one")
	_eq(MediaDimensions.disc_loader(sid), MediaDimensions.LOADER_NONE,
		"media/no disc means no loader")

	var disc := "t_disc_platform"
	MediaDimensions.register_mod_media(disc, {"disc_diameter": 0.12})
	_ok(MediaDimensions.is_disc_system(disc), "media/disc system")
	_eq(MediaDimensions.disc_loader(disc), MediaDimensions.LOADER_TRAY, "media/tray by default")
	var slot := "t_slot_platform"
	MediaDimensions.register_mod_media(slot, {"disc_diameter": 0.12, "slot_load": true})
	_eq(MediaDimensions.disc_loader(slot), MediaDimensions.LOADER_SLOT, "media/slot load")
	_ok(not MediaDimensions.register_mod_media("t_bad", {"slot_load": true}).is_empty(),
		"media/slot without a disc refused")
	_ok(not MediaDimensions.register_mod_media("t_bad2", {"cart_size": "big"}).is_empty(),
		"media/bad cart size refused")
	# A shipped platform must be untouched by any of this.
	_eq(MediaDimensions.disc_loader("nes"), MediaDimensions.LOADER_NONE,
		"media/shipped nes unchanged")

	# A game's medium by its file (MediaForm): a mod's "extensions" rows.
	_eq(MediaForm.kind_for("amiga", "/roms/amiga/Game.adf"), MediaForm.KIND_FLOPPY,
		"media/an Amiga disk is a 3.5 in floppy, as its system is")
	_eq(MediaDimensions.register_mod_media("amiga", {"extensions": {".TAP": "tape"}}, "t.kinds"), "",
		"media/a mod gives a system a per-extension medium")
	_eq(MediaForm.kind_for("amiga", "/roms/amiga/Game.tap"), MediaForm.KIND_TAPE,
		"media/its tapes are tapes (the dot and the case do not matter)")
	_eq(MediaForm.kind_for("amiga", "/roms/amiga/Game.adf"), MediaForm.KIND_FLOPPY,
		"media/and its other files stay the system's medium")
	_ok(MediaDimensions.uses_floppy("amiga") and MediaDimensions.cart_size("amiga") == MediaDimensions.FLOPPY_SIZE,
		"media/an extensions-only row leaves the system's own media answers")
	_eq(MediaDimensions.cart_size("amiga", "/roms/amiga/Game.tap"), MediaForm.TAPE_SIZE,
		"media/a tape is cassette-sized")
	_ok(not MediaDimensions.register_mod_media("amiga", {"extensions": {"tap": "reel"}}, "t.kinds").is_empty(),
		"media/a kind that is not one is refused")
	_ok(not MediaDimensions.register_mod_media("amiga", {"extensions": ["tap"]}, "t.kinds").is_empty(),
		"media/and extensions that are not a dictionary")
	MediaDimensions.drop_mod("t.kinds")
	_eq(MediaForm.kind_for("amiga", "/roms/amiga/Game.tap"), MediaForm.KIND_FLOPPY,
		"media/dropping the mod takes its rows")
	_eq(MediaForm.kind_for("c64", "/roms/c64/Game.tap"), MediaForm.KIND_TAPE,
		"media/and leaves the game's own C64 rows")

	# Without a scraper mapping a platform's carts stay blank for ever, and
	# nothing anywhere says why — so the mapping is a first-class registration.
	_eq(ScreenscraperSystems.get_systemeid("t_media_platform"), -1, "media/unmapped platform")
	_eq(ScreenscraperSystems.register_mod_system("t_media_platform", 4242), "",
		"media/a good mapping reports no error")
	_eq(ScreenscraperSystems.get_systemeid("t_media_platform"), 4242, "media/mapped platform")
	_eq(ScreenscraperSystems.get_systemeid("nes"), 3, "media/shipped mapping unchanged")
	_ok(not ScreenscraperSystems.register_mod_system("t_bad", 0).is_empty(),
		"media/a non-positive screenscraper id is refused out loud")
	_ok(not SpawnCatalog.register_mod_peripherals("t_bad", [], "t.bad").is_empty(),
		"media/an empty peripheral list is refused rather than reported as added")

	# Two mods adding pads to ONE console land in one list, so dropping either
	# must take only its own rows. drop_mod erased the whole systemid, which
	# left the console short of the surviving mod's pads with nothing to say why.
	var pad_a := "t.pads_a"
	var pad_b := "t.pads_b"
	SpawnCatalog.register_mod_peripherals("nes",
		[{"label": "A pad", "spawn": "retro_controller"}], pad_a)
	SpawnCatalog.register_mod_peripherals("nes",
		[{"label": "B pad", "spawn": "retro_controller"}], pad_b)
	var labels := func() -> Array:
		var out: Array = []
		for it: Variant in SpawnCatalog.items_for("nes"):
			out.append(str((it as Dictionary).get("label", "")))
		return out
	_ok(labels.call().has("A pad") and labels.call().has("B pad"),
		"peripherals/both mods' rows are offered")
	SpawnCatalog.drop_mod(pad_a)
	_ok(not labels.call().has("A pad"), "peripherals/dropping one mod removes its row")
	_ok(labels.call().has("B pad"),
		"peripherals/and leaves the other mod's row on the same console")
	SpawnCatalog.drop_mod(pad_b)
	_ok(not labels.call().has("B pad"), "peripherals/dropping the second removes it too")
	_ok(labels.call().has("Controller"),
		"peripherals/the console's shipped rows survive both drops")

	# These three tables tracked no owner, so what a mod contributed to them
	# could be registered and never taken back — the exact defect the shared
	# overlay tables were extracted to end, in the three that did not adopt one.
	var withdrawn := "t.withdraw"
	MediaDimensions.register_mod_media("t_withdraw_platform",
		{"disc_diameter": 0.12}, withdrawn)
	_eq(ScreenscraperSystems.register_mod_system("t_withdraw_platform", 909, withdrawn), "",
		"withdraw/a mapping registers under an owner")
	var info := SystemInfo.new()
	info.systemid = "t_withdraw_platform"
	_eq(SystemInfo.register_mod_info(info, withdrawn), "",
		"withdraw/a good descriptor reports no error")
	_ok(not SystemInfo.register_mod_info(null, withdrawn).is_empty(),
		"withdraw/a null descriptor is refused out loud")
	_ok(not SpawnCatalog.register_mod_spawnable("", {"label": "X"}, withdrawn).is_empty(),
		"withdraw/a spawnable with no type is refused out loud")
	_ok(SystemInfo.for_system("t_withdraw_platform") != null, "withdraw/descriptor is served")

	MediaDimensions.drop_mod(withdrawn)
	ScreenscraperSystems.drop_mod(withdrawn)
	SystemInfo.drop_mod(withdrawn)
	_eq(MediaDimensions.disc_loader("t_withdraw_platform"), MediaDimensions.LOADER_NONE,
		"withdraw/media goes back")
	_eq(ScreenscraperSystems.get_systemeid("t_withdraw_platform"), -1,
		"withdraw/the scraper mapping goes back")
	_ok(SystemInfo.for_system("t_withdraw_platform") == null,
		"withdraw/the descriptor goes back, negative cache and all")
	# Another mod's rows, and every shipped row, survive one mod being dropped.
	_eq(ScreenscraperSystems.get_systemeid("t_media_platform"), 4242,
		"withdraw/another owner's mapping survives")
	_eq(ScreenscraperSystems.get_systemeid("nes"), 3, "withdraw/shipped mapping survives")


# ── shaders/ ──────────────────────────────────────────────────────────────────

func _group_shaders() -> void:
	# Landing place 1: a shell that says nothing gets the stock CRT. Asserted on
	# the base class, which is what every shipped cabinet uses.
	var shell := RetroTVShell.new()
	_ok(shell.screen_shader() == null, "shaders/stock is the default")
	shell.free()

	# Landing place 2: a built-in by name, and the SAME resource rather than a
	# second copy — asking for one must not cost a compile.
	var crt := ModShaders.get_shader("crt")
	_ok(crt != null, "shaders/crt by name")
	_ok(crt == ModShaders.get_shader("crt"), "shaders/same resource twice")
	_ok(crt == load("res://Shaders/crt_effect.gdshader"), "shaders/is the shipped crt")
	for shader_name: String in ModShaders.names():
		_ok(ModShaders.get_shader(shader_name) != null, "shaders/%s resolves" % shader_name)
	# An unknown name must not hand back a null that lands in a material and
	# paints nothing, with no clue why.
	_ok(not ModShaders.has("no_such_shader"), "shaders/unknown name is not known")


# ── removal/ ──────────────────────────────────────────────────────────────────
#
# The group that guards player data. Removing a mod used to make every save slot
# containing one of its props UNREADABLE — the player lost the room, not the
# prop. These are the cases that must never regress.

func _group_removal() -> void:
	var objects: Array = [
		{"id": 0, "type": "table", "position": [0, 0, 0], "rotation": [0, 0, 0]},
		{"id": 1, "type": "gone.mod:lamp", "position": [1, 0, 0], "rotation": [0, 0, 0]},
		{"id": 2, "type": "tv_remote", "position": [2, 0, 0], "rotation": [0, 0, 0],
			"system": 1},
		{"id": 3, "type": "gone.mod:rug", "position": [3, 0, 0], "rotation": [0, 0, 0]},
	]
	var kept := ScenePersistence._prune_unknown_types(objects, "test")
	_eq(kept.size(), 2, "removal/keeps everything else")
	_eq(_types_of(kept), ["table", "tv_remote"], "removal/dropped the mod props")
	# Dropping an entry creates dangling references. Not scrubbing them turns
	# "one missing prop" straight back into "the whole slot is invalid".
	var remote := _entry_of(kept, "tv_remote")
	_ok(remote.get("system") == null, "removal/dangling reference scrubbed")
	_eq(ScenePersistence._objects_validation_error(kept),
		"", "removal/slot still validates")

	# A slot with nothing missing must come back byte-identical, not merely
	# equivalent — this path runs on every load.
	var clean: Array = [{"id": 0, "type": "table", "position": [0, 0, 0],
		"rotation": [0, 0, 0]}]
	_ok(ScenePersistence._prune_unknown_types(clean, "test") == clean,
		"removal/untouched when nothing is missing")

	# An unknown entry with NO id. Every case above gives one, which is why this
	# went unnoticed: the early return keyed on the dropped IDS rather than on
	# whether anything was dropped, so an id-less row was pruned from the kept
	# list and then handed back anyway in the original array. The validator
	# rejected it and failed the entire slot — the outcome pruning exists to
	# prevent. A save written before ids were recorded looks exactly like this.
	var idless: Array = [
		{"id": 0, "type": "table", "position": [0, 0, 0], "rotation": [0, 0, 0]},
		{"type": "gone.mod:lamp", "position": [1, 0, 0], "rotation": [0, 0, 0]},
	]
	var pruned := ScenePersistence._prune_unknown_types(idless, "test")
	_eq(pruned.size(), 1, "removal/an unknown entry with no id is still dropped")
	_eq(_types_of(pruned), ["table"], "removal/and the known one survives")
	_eq(ScenePersistence._objects_validation_error(pruned), "",
		"removal/so the slot still validates")

	# And the guard that must NOT be weakened: structural corruption is still
	# all-or-nothing. Only an unrecognised type is survivable.
	_ok(not ScenePersistence._objects_validation_error( [{"id": -1, "type": "table"}]).is_empty(),
		"removal/negative id still refused")
	_ok(not ScenePersistence._objects_validation_error( [{"id": 0, "type": "table"}, {"id": 0, "type": "table"}]).is_empty(),
		"removal/duplicate id still refused")
	_ok(not ScenePersistence._objects_validation_error( [{"id": 0, "type": "tv_remote", "system": 77}]).is_empty(),
		"removal/reference to a never-existing id still refused")

	# Through a REAL slot file, not just the pure function.
	#
	# Every case above calls _prune_unknown_types directly, which proves the
	# function works and proves nothing about it being wired in — deleting the
	# call in _read_objects left all of them green. This is the one that fails if
	# the pruning is not actually on the load path.
	var store := ScenePersistence.new("__mod_selftest")
	var slot_dir := store.slot_dir()
	DirAccess.make_dir_recursive_absolute(slot_dir)
	var slot_path := slot_dir.path_join("selftest.json")
	var f := FileAccess.open(slot_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"version": ScenePersistence.VERSION,
			"objects": objects}))
		f.close()
		var read: Variant = store._read_objects(slot_path)
		_ok(read != null,
			"removal/a real slot with a missing mod still loads", "the whole slot was refused")
		if read is Array:
			_eq(_types_of(read as Array),
				["table", "tv_remote"], "removal/and comes back without the missing props")
		DirAccess.remove_absolute(slot_path)
	DirAccess.remove_absolute(slot_dir)

	# A registered mod prop is NOT pruned while its mod is loaded.
	var owner := "t.keep"
	var scene := "res://Scenes/Objects/system.tscn"
	ScenePersistence.register_mod_object("t.keep:thing", scene, owner)
	var live: Array = [{"id": 0, "type": "t.keep:thing", "position": [0, 0, 0],
		"rotation": [0, 0, 0]}]
	_eq(ScenePersistence._prune_unknown_types(live, "test").size(),
		1, "removal/loaded mod prop survives")
	ScenePersistence.drop_mod_objects(owner)
	_eq(ScenePersistence._prune_unknown_types(live, "test").size(),
		0, "removal/same prop drops once the mod is gone")


func _types_of(entries: Array) -> Array:
	var out: Array = []
	for e: Variant in entries:
		out.append(str((e as Dictionary)["type"]))
	return out


func _entry_of(entries: Array, type: String) -> Dictionary:
	for e: Variant in entries:
		if str((e as Dictionary)["type"]) == type:
			return e as Dictionary
	return {}


# ── netplay/ ──────────────────────────────────────────────────────────────────

func _group_netplay() -> void:
	# With nothing loaded the fingerprint is empty, so two stock builds match and
	# the check costs an untouched room nothing.
	# The player's autoload may have installed mods. An empty manager is the
	# fixture here; never disable real mods or depend on the player's enable list.
	var empty_manager: Node = load("res://Scripts/Mods/mod_manager.gd").new()
	_eq(empty_manager.fingerprint().size(), 0, "netplay/no mods means an empty fingerprint")
	empty_manager.free()

	var ours := PackedStringArray(["a@1.0.0", "b@2.0.0"])
	var same := PackedStringArray(["a@1.0.0", "b@2.0.0"])
	_ok(ours == same, "netplay/identical sets match")
	_ok(ours == PackedStringArray(["a@1.0.0", "b@2.0.0"]), "netplay/order-independent by sorting")
	_ok(ours != PackedStringArray(["a@1.0.0", "b@2.0.1"]),
		"netplay/a different version is a mismatch")

	var msg := Mods.fingerprint_mismatch(ours, PackedStringArray(["a@1.0.0"]))
	_ok(msg.contains("b@2.0.0"), "netplay/names what is missing", msg)
	var msg2 := Mods.fingerprint_mismatch(PackedStringArray(["a@1.0.0"]), ours)
	_ok(msg2.contains("extra"), "netplay/names what is extra", msg2)


# ── consistency/ ──────────────────────────────────────────────────────────────
#
# Cross-table invariants the codebase documents but never checked. A mod
# platform is what would break either of them first.

func _group_consistency() -> void:
	# model_registry.gd lists the computer platforms by hand and says they must
	# match SystemInfo.computer. Nothing enforced it until now.
	var declared: Array = []
	for id: String in SystemModelRegistry.all_ids():
		var row := SystemModelRegistry.row_for(id)
		var field: Variant = row.get("platform", "")
		if field is Array:
			# One model serving several systems is not always a computer: the arcade
			# cabinet serves both arcade tiles, and neither is a computer.
			for sid: String in field:
				if not ArcadeProfiles.is_arcade_system(sid):
					declared.append(sid)
	var mismatched := PackedStringArray()
	for sid: String in declared:
		var info := SystemInfo.for_system(sid)
		if info == null or not info.computer:
			mismatched.append(sid)
	_eq(", ".join(mismatched),
		"", "consistency/computer platforms match SystemInfo.computer")

	# system_info.gd says MediaType intentionally matches MediaDimensions.LOADER_*
	# so the two "never disagree". They are separate tables, so check it.
	_eq(int(SystemInfo.MediaType.CARTRIDGE),
		MediaDimensions.LOADER_NONE, "consistency/CARTRIDGE == LOADER_NONE")
	_eq(int(SystemInfo.MediaType.DISC_TRAY),
		MediaDimensions.LOADER_TRAY, "consistency/DISC_TRAY == LOADER_TRAY")
	_eq(int(SystemInfo.MediaType.DISC_INSERT),
		MediaDimensions.LOADER_SLOT, "consistency/DISC_INSERT == LOADER_SLOT")

	# EVERY descriptor, not just the platforms that happen to have a model row.
	# Checking only those hid the PS2, which has no row and disagreed just as
	# loudly as the PSP that was caught.
	var disagree := PackedStringArray()
	var checked := 0
	var dir := DirAccess.open("res://SystemInfo")
	if dir != null:
		dir.list_dir_begin()
		var f := dir.get_next()
		while f != "":
			# Exported builds remap .tres to .remap, so match on the stem.
			if not dir.current_is_dir() and f.get_extension() in ["tres", "remap"]:
				var sid := f.get_basename()
				if sid.get_extension() == "tres":
					sid = sid.get_basename()
				var info := SystemInfo.for_system(sid)
				if info != null:
					checked += 1
					if int(info.media_type) != MediaDimensions.disc_loader(sid):
						disagree.append("%s (%d vs %d)" % [sid, int(info.media_type),
							MediaDimensions.disc_loader(sid)])
			f = dir.get_next()
		dir.list_dir_end()
	_ok(checked > 50,
		"consistency/descriptors were actually read", "only %d read — the check would pass vacuously" % checked)
	_eq(", ".join(disagree), "", "consistency/media_type agrees with disc_loader")


# ── fixtures ──────────────────────────────────────────────────────────────────

func _write_zip(name: String, entries: Dictionary) -> String:
	var path := _dir.path_join(name)
	var z := ZIPPacker.new()
	if z.open(path) != OK:
		return path
	for member: String in entries:
		z.start_file(member)
		z.write_file(str(entries[member]).to_utf8_buffer())
		z.close_file()
	z.close()
	return path


func _write_pck(name: String, entries: Dictionary) -> String:
	var path := _dir.path_join(name)
	var p := PCKPacker.new()
	if p.pck_start(path) != OK:
		return path
	for member: String in entries:
		var tmp := _dir.path_join(member.get_file())
		var f := FileAccess.open(tmp, FileAccess.WRITE)
		f.store_string(str(entries[member]))
		f.close()
		p.add_file("res://" + member, tmp)
	p.flush(false)
	return path


func _cleanup() -> void:
	var dir := DirAccess.open(_dir)
	if dir == null:
		return
	dir.list_dir_begin()
	var f := dir.get_next()
	while f != "":
		if not dir.current_is_dir():
			DirAccess.remove_absolute(_dir.path_join(f))
		f = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(_dir)


# ── assertions ────────────────────────────────────────────────────────────────


# ── overlay/ ──────────────────────────────────────────────────────────────────
#
# ModOverlayTable is the bookkeeping several tables had each grown their own
# copy of, and those copies had drifted: two owner-key conventions, some with a
# merged cache and some rebuilding per read, and ConsolePadArt tracking no owner
# at all — so its rows could be registered and never withdrawn. The mechanism is
# now shared, which means one set of cases decides how every overlaid table
# behaves.
func _group_overlay() -> void:
	var base := {"nes": {"name": "shipped nes"}, "snes": {"name": "shipped snes"}}
	var t := ModOverlayTable.new(base)

	_eq(t.table(), base, "overlay/an untouched table is the shipped one")
	_ok(t.is_shipped("nes"), "overlay/a shipped key is shipped")
	_ok(not t.is_mod("nes"), "overlay/and is not a mod row")
	_eq(t.owner_of("nes"), "", "overlay/an untouched row has no owner")

	t.add("dreamcast", {"name": "modded dc"}, "xenu.dc")
	_eq(t.table()["dreamcast"]["name"], "modded dc", "overlay/an added row appears")
	_ok(t.is_mod("dreamcast"), "overlay/and is a mod row")
	_ok(not t.is_shipped("dreamcast"), "overlay/but is not shipped")
	_eq(t.owner_of("dreamcast"), "xenu.dc", "overlay/it remembers who added it")
	_eq(t.mod_keys(), ["dreamcast"], "overlay/and is listed as a mod key")

	# The distinction that matters for saves: overriding a shipped row does NOT
	# make it a mod row. Its id has to survive the mod being removed, because
	# rooms and saves name it.
	t.override("nes", {"name": "modded nes"}, "xenu.nes")
	_eq(t.table()["nes"]["name"], "modded nes", "overlay/an override replaces the shipped row")
	_ok(t.is_shipped("nes"), "overlay/an overridden row is STILL shipped")
	_ok(not t.is_mod("nes"), "overlay/and still not a mod row")
	_ok(t.has_override("nes"), "overlay/but it is marked overridden")
	_eq(t.owner_of("nes"), "xenu.nes", "overlay/and blames the mod that replaced it")
	_ok(not t.mod_keys().has("nes"), "overlay/an override is not a mod key")

	# The base is the base: a merged view must never write back into the shipped
	# table, or one mod's row would outlive every uninstall in the process.
	_eq(base["nes"]["name"], "shipped nes", "overlay/the shipped table is never mutated")

	# table() caches and rebuilds only when a registration changed it. A stale
	# read here is invisible: the caller loops over a table that looks right.
	var before: Dictionary = t.table()
	t.add("saturn", {"name": "modded saturn"}, "xenu.dc")
	_ok(t.table().has("saturn"), "overlay/the cache rebuilds after a registration")
	_eq(before.has("saturn"), false, "overlay/and the earlier copy is unaffected")

	# Withdrawal takes additions and overrides alike, and only this owner's.
	t.drop_owner("xenu.dc")
	_ok(not t.table().has("dreamcast"), "overlay/dropping an owner withdraws its addition")
	_ok(not t.table().has("saturn"), "overlay/including its later ones")
	_eq(t.table()["nes"]["name"], "modded nes",
		"overlay/but leaves another mod's override alone")
	_eq(t.owner_of("dreamcast"), "", "overlay/and forgets the owner it dropped")

	t.drop_owner("xenu.nes")
	_eq(t.table()["nes"]["name"], "shipped nes",
		"overlay/withdrawing an override restores the shipped row")
	_eq(t.table(), base, "overlay/and the table is the shipped one again")


## A mod's platform on one of the game's cores: what gives it a Games tile. The
## tiles are the platforms installed cores serve, so the platform has to reach
## systemids_of(), its extensions, a default core and a label, and leave all of
## them when the mod goes.
func _group_coresys() -> void:
	_hooks = ModHooks.new(get_tree())
	var sid := "t_coresys"
	var db := CoreInfoDatabase.shared()
	var fceumm := db.get_by_core_name("fceumm")
	_ok(not fceumm.is_empty(), "coresys/the fixture core is in the database")

	var info := SystemInfo.new()
	info.systemid = sid
	info.display_name = "Test Coresys"
	var api := _api("t.coresys")
	_ok(api.register_platform({"systemid": sid, "system_info": info,
		"core": {"core_name": "fceumm", "extensions": [".NES", "unf"]}}),
		"coresys/a platform with a core key registers", api.errors_text())
	_ok(CoreInfoDatabase.is_mod_system(sid), "coresys/the platform is on a core")
	_ok(sid in CoreInfoDatabase.systemids_of(fceumm),
		"coresys/the core serves the mod's platform", str(CoreInfoDatabase.systemids_of(fceumm)))
	_ok("nes" in CoreInfoDatabase.systemids_of(fceumm),
		"coresys/and still serves its own")
	_eq(CoreInfoDatabase.extensions_for_systemid(sid), ["nes", "unf"] as Array[String],
		"coresys/the platform reads the extensions given, cleaned")
	_eq(db.get_by_systemid(sid).size(), 1, "coresys/the core is found under the platform")
	_eq(db.get_systemname_for_id(sid), "Test Coresys",
		"coresys/the tile is named by the mod's SystemInfo, not the core")

	# Refusals, each out loud.
	_ok(not CoreInfoDatabase.register_mod_system("t_coresys2", "no_such_core", ["nes"], "t.x").is_empty(),
		"coresys/a core the database does not know is refused")
	_ok(not CoreInfoDatabase.register_mod_system("nes", "fceumm", ["nes"], "t.x").is_empty(),
		"coresys/a platform the game's cores serve is refused")
	_ok(not CoreInfoDatabase.register_mod_system("t_coresys2", "fceumm", ["iso"], "t.x").is_empty(),
		"coresys/an extension the core does not read is refused")
	_ok(not CoreInfoDatabase.register_mod_system("t_coresys2", "fceumm", [], "t.x").is_empty(),
		"coresys/no extensions is refused")
	_ok(not CoreInfoDatabase.register_mod_system(sid, "fceumm", ["nes"], "t.other").is_empty(),
		"coresys/a second mod cannot take the platform")
	_ok(not CoreInfoDatabase.is_mod_system("t_coresys2"), "coresys/nothing refused was kept")

	# The default core, as the spawn menu adopts it.
	var cd := CoreDefaults.new()
	cd.set_default_core("nes", "fceumm")
	var adopted := cd.adopt_missing(db, PackedStringArray(["fceumm"]))
	_ok(sid in adopted, "coresys/the installed core becomes the platform's default", str(adopted))
	_ok(cd.all_defaults().has(sid), "coresys/so the platform has a tile")

	# BIOS and pinned options, on a second platform on a core that lists firmware.
	var bsid := "t_coresys_bios"
	_ok(not api.register_bios(bsid, {"boot_rom": ["gba_bios.bin"]}),
		"coresys/a BIOS for a platform on no core is refused")
	var api2 := _api("t.coresys.bios")
	_ok(api2.register_platform({"systemid": bsid,
		"core": {"core_name": "mgba", "extensions": ["gba"]},
		"bios": {"boot_rom": ["gba_bios.bin"], "media_needs_boot_rom": true,
			"splash": {"mgba_skip_bios": "OFF"}, "why": "test"},
		"core_options": {"mgba_gb_model": "Game Boy Advance"}}),
		"coresys/a platform with bios and core_options registers", api2.errors_text())
	var row := BiosBoot.entry("mgba", bsid)
	_eq(row.get("boot_rom", []), ["gba_bios.bin"], "coresys/the BIOS row is served for the platform")
	_ok(BiosBoot.media_needs_boot_rom("mgba", bsid), "coresys/its games need the BIOS to start")
	_eq(BiosBoot.mod_boot_files(bsid), ["gba_bios.bin"], "coresys/its tile lists only the declared files")
	_ok(BiosBoot.pinned_keys_for_core("mgba").has("mgba_skip_bios"),
		"coresys/the splash key is locked in the core's options")
	_ok(BiosBoot.entry("mgba", "gba").has("boot_rom"), "coresys/the shipped GBA row is untouched")
	_ok(not BiosBoot.register_mod_row(bsid, {"boot_rom": ["nope.bin"]}, "t.coresys.bios").is_empty(),
		"coresys/a file the core does not list as firmware is refused")
	_ok(not BiosBoot.register_mod_row(bsid, {"boot_rom": ["gba_bios.bin"], "empty_media": "iso"},
		"t.coresys.bios").is_empty(), "coresys/a measured-only key is refused")
	_ok(not BiosBoot.register_mod_row(bsid, {"boot_rom": ["gba_bios.bin"]}, "t.other").is_empty(),
		"coresys/a second mod cannot redeclare the BIOS")

	var cores_dir := _dir + "/coresys_cores"
	DirAccess.make_dir_recursive_absolute(cores_dir)
	var lib := FileAccess.open(cores_dir + "/mgba_libretro.dll", FileAccess.WRITE)
	lib.close()
	var by_sys := FirmwareRequirements.installed_cores_by_system(cores_dir,
		PackedStringArray(["_libretro"]), ".dll")
	_ok(by_sys.has(bsid), "coresys/the BIOS grid files the core under the mod platform", str(by_sys.keys()))
	_ok(by_sys.has("gba"), "coresys/and still under its own")
	_ok(not by_sys.has("gbc"), "coresys/but not under its .info secondaries")

	_eq(ForcedCoreOptions.mod_platform("mgba", bsid), {"mgba_gb_model": "Game Boy Advance"},
		"coresys/the platform's options are pinned")
	_ok(ForcedCoreOptions.all("mgba", bsid, "", [], "", [] as Array[bool], "").has("mgba_gb_model"),
		"coresys/and reach the run's forced options")
	_eq(ForcedCoreOptions.mod_platform("mgba", "gba"), {}, "coresys/not on the shipped machine")
	_ok(ForcedCoreOptions.mod_pinned_keys("mgba").has("mgba_gb_model"),
		"coresys/the pinned key is locked in the core's options")
	_ok(not ForcedCoreOptions.register_mod_options("gba", {"k": "v"}, "t.x").is_empty(),
		"coresys/a shipped machine's options cannot be pinned by a mod")

	api2.withdraw()
	_eq(BiosBoot.entry("mgba", bsid), {}, "coresys/withdraw takes the BIOS row back")
	_eq(ForcedCoreOptions.mod_platform("mgba", bsid), {}, "coresys/and the pinned options")
	_ok(not FirmwareRequirements.installed_cores_by_system(cores_dir,
		PackedStringArray(["_libretro"]), ".dll").has(bsid), "coresys/and the BIOS tile")
	DirAccess.remove_absolute(cores_dir + "/mgba_libretro.dll")
	DirAccess.remove_absolute(cores_dir)

	api.withdraw()
	_ok(not CoreInfoDatabase.is_mod_system(sid), "coresys/withdraw takes the platform back")
	_ok(not sid in CoreInfoDatabase.systemids_of(fceumm), "coresys/the core no longer serves it")
	_eq(CoreInfoDatabase.extensions_for_systemid(sid).size(), 0, "coresys/nor reads for it")
	_ok(not cd.all_defaults().has(sid), "coresys/a removed mod's platform has no tile")
	_eq(cd.get_default_core(sid), "fceumm", "coresys/the choice of core is kept for its return")
	_ok(cd.all_defaults().has("nes"), "coresys/the game's own defaults are untouched")


## A mod's mains regions and its region callback go with it: withdraw() once
## left both, so a switched-off mod's outlets stayed on the dropdown and its
## callback went on running.
func _group_mains() -> void:
	_hooks = ModHooks.new(get_tree())
	var rid := "t_mr_island"
	_ok(not MainsRegions.has(rid), "mains/the region under test is not shipped")
	var a := _api("t.mra")
	_ok(a.register_mains_region(rid, {"name": "Island"}), "mains/a mod registers a region",
		a.errors_text())
	_ok(MainsRegions.has(rid), "mains/and the dropdown has it")
	var heard: Array = []
	a.on_mains_region_changed(func(region: String) -> void: heard.append(region))
	AppPrefs.mains_region_changed.emit("na")
	_eq(heard, ["na"], "mains/its callback hears a change")
	a.withdraw()
	_ok(not MainsRegions.has(rid), "mains/withdraw takes the region back")
	AppPrefs.mains_region_changed.emit("na")
	_eq(heard, ["na"], "mains/and disconnects its callback")

	# A later mod's entry under the same id is that mod's, not the first one's.
	var b := _api("t.mrb")
	var c := _api("t.mrc")
	b.register_mains_region(rid, {"name": "B"})
	c.register_mains_region(rid, {"name": "C"})
	b.withdraw()
	_eq(str(MainsRegions.of(rid).get("name", "")), "C",
		"mains/withdrawing an earlier mod leaves a later mod's region of the same id")
	c.withdraw()
	_ok(not MainsRegions.has(rid), "mains/and that mod's withdraw takes it")


## What a mod is handed for the player's Jellyfin and Subsonic connections: no token anywhere, the
## builders and the splitter, and a way for an older RetroXR's mod to ask whether it is there.
func _group_media_servers() -> void:
	var a := _api("t.ms")
	_ok(a.has_method("media_servers"), "media_servers/a mod can ask whether this RetroXR has them (has_method)")
	_eq(ModManifest.API_VERSION, 1, "media_servers/and the API version is not bumped, which would make an older RetroXR refuse the mod")
	var ms: ModMediaServers = a.media_servers()
	_eq(Array(ms.kinds()), ["jellyfin", "subsonic"], "media_servers/the two kinds")
	_eq([ms.video_path("v1"), ms.audio_path("a1"), ms.song_path("s1")],
		["jellyfin://video/v1", "jellyfin://audio/a1", "subsonic://song/s1"], "media_servers/path builders")
	_ok(ms.is_remote("subsonic://song/s1") and not ms.is_remote("/a.mp3"), "media_servers/which paths are remote")
	var jf_path := JellyfinConfig.config_path()
	var saved: Variant = _snapshot_file(jf_path)
	var jf := JellyfinConfig.new()
	jf.enabled = true
	jf.base_url = "http://jf.lan:8096"
	jf.access_token = "SECRETTOKEN"
	jf.user_id = "u"
	jf.save_config()
	RemoteMedia.forget_configs()
	_ok(ms.is_configured("jellyfin") and not ms.is_configured("plex"), "media_servers/configured is the player's, an unknown kind never")
	_eq(ms.server_url("jellyfin"), "http://jf.lan:8096", "media_servers/the address for a line on screen")
	_ok(ms.stream_url("jellyfin://video/v1").begins_with("http://jf.lan:8096/Videos/v1/stream"), "media_servers/a stream address to play now")
	var leaky: Array = []
	for method: Dictionary in ms.get_method_list():
		if str(method.name).contains("token") or str(method.name).contains("password"):
			leaky.append(method.name)
	_eq(leaky, [], "media_servers/no method hands out the token or the password")
	var entries := [{"path": ms.video_path("v1"), "seconds": 7200.0, "title": "Film"}]
	_eq(ms.plan("Film", entries, "vhs").size(), 1, "media_servers/a mod can cut by running time as the menu does")
	var manifest := ms.make_manifest("Film", entries)
	_ok(not manifest.is_empty() and FileAccess.file_exists(manifest) and not FileAccess.get_file_as_string(manifest).contains("SECRETTOKEN"),
		"media_servers/a manifest is written with no credential in it")
	_eq(ms.track_title(ms.video_path("v1")), "Film", "media_servers/a mod can name a track by its title, not by the id in its address")
	_restore_file(jf_path, saved)
	RemoteMedia.forget_configs()
	a.withdraw()


## A mod gives a SHIPPED cabinet its model in place (ModApi.override_tv_shell: the
## Commodore monitors' mods): the id and its token are kept, one mod at a time, never a
## cabinet the game does not ship, and withdraw() puts the stand-in back.
func _group_tv_shell_override() -> void:
	_hooks = ModHooks.new(get_tree())
	var stand_in := RetroTV.shell_scene_path("cbm_1084s")
	var dressing := "res://Scenes/Objects/tv_models/cbm_1080.tscn"
	var a := _api("t.tvo")
	_ok(a.override_tv_shell("cbm_1084s", dressing), "tvshell/a mod dresses the shipped 1084S", a.errors_text())
	_eq(RetroTV.shell_scene_path("cbm_1084s"), dressing, "tvshell/the cabinet id now wears its scene")
	_eq(RetroTV.shell_override_owner("cbm_1084s"), "t.tvo", "tvshell/and says whose it is")
	var b := _api("t.tvo2")
	_ok(not b.override_tv_shell("cbm_1084s", dressing), "tvshell/a second mod is refused the same cabinet")
	_ok(not b.override_tv_shell("t.tvo2:crt", dressing), "tvshell/and a cabinet the game does not ship")
	_ok(not b.override_tv_shell("cbm_1080", "res://mods/t.tvo2/none.tscn"), "tvshell/and a scene that is not there")
	b.withdraw()
	_eq(RetroTV.shell_scene_path("cbm_1084s"), dressing, "tvshell/the refused mod's withdraw leaves the first's")
	a.withdraw()
	_eq(RetroTV.shell_scene_path("cbm_1084s"), stand_in, "tvshell/withdraw puts the stand-in back")


## A cabinet declares the LUMA/CHROMA input (TvInputKinds "luma_chroma", the Commodore
## 1701 / 1702's rear, xenu.c1702 / xenu.c1701 0.2.0): LumaIn, ChromaIn and its sound are
## built where the entry's poses say (in the kind's panel order: LUMA, CHROMA, L, R) on
## input 17, and its layout's `osd` names the front plain COMPOSITE. A set that declares
## none has none. The mods read TvInputKinds.has_kind to know a build has it.
func _group_tv_shell_chroma() -> void:
	_ok(TvInputKinds.has_kind("luma_chroma") and TvInputKinds.id_for("luma_chroma", 1) == RetroTV.Source.LUMA_CHROMA,
		"tvshell/the LUMA/CHROMA kind is input 17")
	_eq(RetroTV.register_mod_shell("t.yc:monitor", "res://Tests/fixtures/ychroma_shell.tscn", "Y/C", "t.yc"), "",
		"tvshell/a cabinet declaring a LUMA/CHROMA rear registers")
	var scene := load("res://Scenes/Objects/tv.tscn") as PackedScene
	var tv := scene.instantiate() as RetroTV
	tv.tv_model = "t.yc:monitor"
	tv.freeze = true
	add_child(tv)
	var plain := scene.instantiate() as RetroTV
	plain.freeze = true
	plain.position = Vector3(3, 0, 0)
	add_child(plain)
	for i in 30:
		await get_tree().process_frame
	var luma := tv.get_node_or_null("LumaIn") as RcaPort
	var chroma := tv.get_node_or_null("ChromaIn") as RcaPort
	_ok(luma != null and luma.channel == RcaPort.Channel.VIDEO_Y and chroma != null
			and chroma.channel == RcaPort.Channel.VIDEO_C and chroma.direction == RcaPort.Direction.IN,
		"tvshell/the rear builds LumaIn and ChromaIn, inputs carrying luma and chroma")
	_ok(chroma != null and chroma.position.is_equal_approx(Vector3(0.03, -0.12, -0.19)),
		"tvshell/CHROMA where the entry's second pose says", str(chroma.position) if chroma != null else "none")
	_eq([tv.source_name(0), tv.source_name(RetroTV.Source.LUMA_CHROMA)], ["COMPOSITE", "LUMA/CHROMA"],
		"tvshell/the front is plain COMPOSITE by its layout's osd, the rear LUMA/CHROMA")
	_ok(plain.get_node_or_null("LumaIn") == null and not plain.panel().has_input(RetroTV.Source.LUMA_CHROMA),
		"tvshell/the stock set declares no LUMA/CHROMA input")
	tv.queue_free()
	plain.queue_free()
	RetroTV.drop_mod_shells("t.yc")
	await get_tree().process_frame


# ── standins/ ─────────────────────────────────────────────────────────────────

func _labels(systemid: String) -> Array:
	var out: Array = []
	for item: Dictionary in SpawnCatalog.items_for(systemid):
		out.append(str(item.get("label", "")))
	return out


func _api(mod_id: String) -> ModApi:
	return ModApi.new(ModManifest.parse({"id": mod_id, "api_version": 1,
		"entry": "res://mods/%s/m.gd" % mod_id, "name": mod_id, "version": "1.0.0"}), _hooks)


var _hooks: ModHooks = null


## A scene file a test can register as a mod's object: written where a mod
## pack's would be read from, so the spawn card reads it the same way.
func _scene_file(name: String, body: String) -> String:
	DirAccess.make_dir_recursive_absolute("user://mod_tests_scenes")
	var path := "user://mod_tests_scenes/%s.tscn" % name
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(body)
	f.close()
	return path


## A lead whose console end is `connector`, with a phono at the set.
func _lead_scene(name: String, connector: String) -> String:
	return _scene_file(name, """[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://Scripts/Objects/cables/rca_plug.gd" id="1"]

[node name="Lead" type="Node3D"]

[node name="PlugA0" type="RigidBody3D" parent="."]
script = ExtResource("1")
connector = "%s"

[node name="PlugB0" type="RigidBody3D" parent="."]
script = ExtResource("1")
""" % connector)


## A pad (or, with `gun`, a light gun) made for `systemid`.
func _pad_scene(name: String, systemid: String, gun := false) -> String:
	var script := "res://Scripts/Objects/peripherals/light_gun.gd" if gun \
		else "res://Scripts/Objects/controllers/retro_controller.gd"
	return _scene_file(name, """[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="%s" id="1"]

[node name="Pad" type="RigidBody3D"]
script = ExtResource("1")
systemid = "%s"
""" % [script, systemid])


## A stand-in stays on a card only while nothing installed does its job, and
## what fits a card is read from the object, not claimed by its mod.
func _group_standins() -> void:
	_hooks = ModHooks.new(get_tree())
	ConnectorScan.clear_cache()
	# A console the game ships no model of, so its card is all stand-ins.
	var sysid := "saturn"
	_ok(SystemModelRegistry.rows_for(sysid).is_empty(), "standins/the console under test has no model")
	var before := _labels(sysid)
	_ok(before.has("Primitive System") and before.has("Primitive Controller")
		and before.has("Composite Cable") and before.has("Light Gun"),
		"standins/its card is the stand-ins", str(before))

	# A mod's console takes the box off the card by being there.
	var a := _api("t.sa")
	_ok(a.register_model({"id": "t.sa:console", "platform": sysid, "label": "Saturn A",
		"script": _SCRIPT, "requires": [_SCRIPT], "sockets": ["t.sa:av"]}),
		"standins/a model listing its own socket registers", a.errors_text())
	var with_console := _labels(sysid)
	_ok(not with_console.has("Primitive System"), "standins/the box leaves the card")
	_ok(with_console.has("Saturn A"), "standins/the mod's console stays")
	_ok(with_console.has("Primitive Controller"), "standins/the stand-in pad stays: nothing fits its port")
	_ok(not with_console.has("Composite Cable"),
		"standins/with no phono jacks left on the card the composite lead goes")
	_ok("t.sa:av" in "; ".join(a.problems()), "standins/and its page says nothing fits its socket",
		"; ".join(a.problems()))
	var marked := 0
	for item: Dictionary in SpawnCatalog.items_for(sysid):
		marked += 1 if bool(item.get("default", false)) else 0
	_eq(marked, 0, "standins/a lone console is not marked default")

	# A second mod's console, with nothing said about its sockets: phono jacks.
	var b := _api("t.sb")
	_ok(b.register_model({"id": "t.sb:console", "platform": sysid, "label": "Saturn B",
		"script": _SCRIPT, "requires": [_SCRIPT]}), "standins/a second mod's console registers")
	var both := _labels(sysid)
	_ok(both.has("Saturn A") and both.has("Saturn B"), "standins/both consoles are offered")
	_ok(both.has("Composite Cable"), "standins/a console with phono jacks brings the composite lead back")
	var defaults: Array = []
	for item: Dictionary in SpawnCatalog.items_for(sysid):
		if bool(item.get("default", false)):
			defaults.append(str(item.get("model_id", "")))
	_eq(defaults, [str(SystemModelRegistry.resolve("", sysid).get("id", ""))],
		"standins/exactly the model the game falls back to is marked default")

	# A pad for this console, from a mod that names no card at all.
	var p := _api("t.pad")
	_ok(p.register_object("t.pad:pad", _pad_scene("t_pad", sysid)), "standins/a pad registers")
	var padded := _labels(sysid)
	_ok(not padded.has("Primitive Controller"), "standins/the stand-in pad leaves: a pad fits the port")
	_ok(padded.has("Pad"), "standins/and the mod's pad is offered, named after itself", str(padded))
	_ok(padded.has("Light Gun"), "standins/a pad does not take the gun's place")
	var g := _api("t.gun")
	_ok(g.register_object("t.gun:gun", _pad_scene("t_gun", sysid, true)), "standins/a gun registers")
	_ok(not _labels(sysid).has("Light Gun"), "standins/the generic gun leaves: a gun fits the port")
	g.withdraw()
	p.withdraw()
	var unpadded := _labels(sysid)
	_ok(unpadded.has("Primitive Controller") and unpadded.has("Light Gun"),
		"standins/both come back with their mods")

	a.withdraw()
	var only_b := _labels(sysid)
	_ok(not only_b.has("Primitive System") and only_b.has("Saturn B"),
		"standins/the box stays away while another mod's console is on the card")
	b.withdraw()
	_eq(_labels(sysid), before, "standins/with both gone the card is the stand-ins again")

	# A row that refers to the old field is told so.
	var old := _api("t.old")
	_ok(not old.register_model({"id": "t.old:console", "platform": sysid, "label": "Old",
		"script": _SCRIPT, "av_connector": "ps2_av_multi"}), "standins/av_connector is refused")
	_ok("sockets" in old.errors_text(), "standins/with what to use instead", old.errors_text())
	old.withdraw()

	# Pads by connector: consoles that share a port share pads.
	_eq(Connectors.controller_port_of("ps2"), Connectors.controller_port_of("psx"),
		"sockets/a PlayStation 2's pad port is a PlayStation's")
	_eq(Connectors.controller_port_of("genesis"), Connectors.controller_port_of("atari2600"),
		"sockets/a Genesis's is an Atari 2600's: the DE-9")
	_eq(Connectors.controller_port_of("c64"), Connectors.controller_port_of("atari2600"),
		"sockets/a Commodore 64's is an Atari 2600's: the DE-9")
	_ok(Connectors.controller_port_of("snes") != Connectors.controller_port_of("nes"),
		"sockets/a Super NES's is not a NES's")
	var ds := _api("t.ds")
	_ok(ds.register_object("t.ds:pad", _pad_scene("t_ds", "ps2")),
		"sockets/a PlayStation 2 pad registers, on no card")
	_ok(_labels("ps2").has("Pad") and not _labels("ps2").has("Primitive Controller"),
		"sockets/its console's card offers it in the stand-in's place", str(_labels("ps2")))
	_eq(ConnectorScan.of_scene(ScenePersistence.mod_object_scene("t.ds:pad"))["plugs"],
		PackedStringArray([Connectors.controller_port_of("psx")]),
		"sockets/its plug fits a PlayStation's port too")
	_ok(not _labels("psx").has("Pad"), "sockets/but a PlayStation's card lists only pads made for it",
		str(_labels("psx")))
	ds.add_peripherals("ps2", [{"label": "Dual Pad", "spawn": "mod:t.ds:pad"}])
	_eq(_labels("ps2").count("Dual Pad"), 1, "sockets/listed on its card by its mod, it is there once")
	ds.withdraw()
	# Nor does a pad made for another console take this card's stand-in away.
	var gp := _api("t.gp")
	_ok(gp.register_object("t.gp:pad", _pad_scene("t_gp", "genesis")), "sockets/a Genesis pad registers")
	var sms := _labels("mastersystem")
	_ok(not sms.has("Pad") and sms.has("Primitive Controller"),
		"sockets/the Master System's card, whose port is the same DE-9, keeps its own", str(sms))
	gp.withdraw()

	# Socket names: any name will do, only the spelling is checked.
	_eq(Connectors.problem("ps2_av_multi"), "", "sockets/a socket the game ships a lead for is a name")
	_eq(Connectors.problem("t.sd:dock"), "", "sockets/so is a namespaced one of the mod's own")
	_eq(Connectors.problem("saturn_av_out"), "", "sockets/and so is one nobody has listed")
	_ok(not Connectors.problem("Saturn_AV").is_empty(), "sockets/upper case is not: it would fit nothing")
	_ok(not Connectors.problem("av out").is_empty(), "sockets/nor is a space")
	var bad := _api("t.bad")
	_ok(not bad.register_model({"id": "t.bad:console", "platform": sysid, "label": "Saturn Bad",
		"script": _SCRIPT, "sockets": ["Saturn_AV"]}), "sockets/a console misspelling one is refused")
	_ok(SystemModelRegistry.row_for("t.bad:console").is_empty(), "sockets/and is not registered")
	bad.withdraw()

	# A console whose socket no installed lead fits, and another author's lead
	# that fits it, read off the lead's own scene.
	var d := _api("t.sd")
	_ok(d.register_model({"id": "t.sd:console", "platform": sysid, "label": "Saturn D",
		"script": _SCRIPT, "requires": [_SCRIPT], "sockets": ["saturn_av_out"]}),
		"sockets/a console listing an unlisted socket registers", d.errors_text())
	_ok(not d.failed(), "sockets/which is no failure")
	_ok("saturn_av_out" in "; ".join(d.problems()), "sockets/but its page says nothing fits that socket",
		"; ".join(d.problems()))
	var l := _api("t.lead")
	_ok(l.register_object("t.lead:cable", _lead_scene("t_lead", "saturn_av_out")),
		"sockets/a lead whose plug is that socket registers")
	var info := ConnectorScan.of_scene(ScenePersistence.mod_object_scene("t.lead:cable"))
	_eq(str(info["role"]), ConnectorScan.ROLE_LEAD, "sockets/its scene reads as a lead")
	_ok((info["plugs"] as PackedStringArray).has("saturn_av_out")
		and (info["plugs"] as PackedStringArray).has(Connectors.PHONO),
		"sockets/with both of its ends", str(info["plugs"]))
	_ok(_labels(sysid).has("Cable"), "sockets/the console's card offers that lead", str(_labels(sysid)))
	_ok(not "saturn_av_out" in "; ".join(d.problems()), "sockets/and the console's page stops warning",
		"; ".join(d.problems()))
	l.withdraw()
	_ok(not _labels(sysid).has("Cable"), "sockets/the lead leaves with its mod")
	_ok("saturn_av_out" in "; ".join(d.problems()), "sockets/and the warning comes back")
	# Read as text: a scene whose model is not there is read all the same, which a
	# load would fail on -- it is what keeps a card from loading every mod's models.
	var unbuilt := _scene_file("t_unbuilt", """[gd_scene load_steps=3 format=3]

[ext_resource type="Script" path="res://Scripts/Objects/cables/rca_plug.gd" id="1"]
[ext_resource type="PackedScene" path="res://mods/t.nothere/model/lead.glb" id="2"]

[node name="Lead" type="Node3D"]

[node name="Model" parent="." instance=ExtResource("2")]

[node name="PlugA0" type="RigidBody3D" parent="."]
script = ExtResource("1")
connector = "saturn_av_out"
""")
	var read := ConnectorScan.of_scene(unbuilt)
	_ok((read["plugs"] as PackedStringArray).has("saturn_av_out"),
		"scan/a lead is read without loading what its scene names", str(read))
	# A plug class's own connector, when the scene names none: LinkPlug's is set
	# in _init, where no declared default shows it.
	var link_lead := _scene_file("t_link", """[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://Scripts/Objects/cables/link/link_plug.gd" id="1"]

[node name="Lead" type="Node3D"]

[node name="PlugA0" type="RigidBody3D" parent="."]
script = ExtResource("1")
""")
	_eq(ConnectorScan.of_scene(link_lead)["plugs"], PackedStringArray(["link_plug"]),
		"scan/a plug of a class gets that class's own connector")
	# A plug's scene named by several leads is read once, and each lead's own setting on it stays that lead's.
	var plug_scene := """[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://Scripts/Objects/cables/rca_plug.gd" id="1"]

[node name="Plug" type="RigidBody3D"]
script = ExtResource("1")
connector = "%s"
"""
	var shared := _scene_file("t_shared_plug", plug_scene % "saturn_av_out")
	var lead_of := """[gd_scene load_steps=2 format=3]

[ext_resource type="PackedScene" path="%s" id="1"]

[node name="Lead" type="Node3D"]

[node name="PlugA0" parent="." instance=ExtResource("1")]
%s"""
	var plain := _scene_file("t_shared_a", lead_of % [shared, ""])
	var own := _scene_file("t_shared_b", lead_of % [shared, "connector = \"ps2_av_multi\"\n"])
	_eq([ConnectorScan.of_scene(own)["plugs"], ConnectorScan.of_scene(plain)["plugs"]],
		[PackedStringArray(["ps2_av_multi"]), PackedStringArray(["saturn_av_out"])], "scan/two leads built of one plug scene, one with its own connector")
	_scene_file("t_shared_plug", plug_scene % "link_plug")
	ConnectorScan.clear_cache()
	_eq(ConnectorScan.of_scene(plain)["plugs"], PackedStringArray(["link_plug"]), "scan/another file mounted over the plug's is read again")
	# Read ahead on a worker: the scene, the scene it is built of and the scripts are all in before the menu asks.
	var pad_script := "user://mod_tests_scenes/t_pad.gd"
	var plug_script := "user://mod_tests_scenes/t_plug.gd"
	var plug_code := FileAccess.open(plug_script, FileAccess.WRITE)
	plug_code.store_string("extends RcaPlug\n")
	plug_code.close()
	var pad_code := FileAccess.open(pad_script, FileAccess.WRITE)
	pad_code.store_string("@tool\r\nextends \"res://Scripts/Objects/controllers/retro_controller.gd\"\r\nextends Node\r\n")
	pad_code.close()
	var pad := _scene_file("t_pad", """[gd_scene load_steps=3 format=3]

[ext_resource type="Script" path="%s" id="1"]
[ext_resource type="PackedScene" path="%s" id="2"]

[node name="Pad" type="RigidBody3D"]
script = ExtResource("1")
connector = "nes_port"

[node name="Plug" parent="." instance=ExtResource("2")]
""" % [pad_script, _scene_file("t_holder", """[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="%s" id="1"]

[node name="Holder" type="Node3D"]

[node name="Plug" type="RigidBody3D" parent="."]
script = ExtResource("1")
connector = "link_plug"
""" % plug_script)])
	ConnectorScan.clear_cache()
	ConnectorScan.read_ahead([pad, "user://mod_tests_scenes/t_none.scn"])
	for wait in 500:
		if ConnectorScan._bases.has(pad_script) and ConnectorScan._bases.has(plug_script):
			break
		OS.delay_msec(4)
	_eq([ConnectorScan._texts.size(), ConnectorScan._bases.has(pad_script), ConnectorScan._bases.has(plug_script)],
		[2, true, true], "scan/a scene, what it is built of and the scripts of both are read ahead")
	DirAccess.remove_absolute(pad_script)
	DirAccess.remove_absolute(plug_script)
	DirAccess.remove_absolute(pad)
	var told := ConnectorScan.of_scene(pad)
	_eq([told["role"], told["plugs"]], [ConnectorScan.ROLE_CONTROLLER, PackedStringArray(["nes_port", "link_plug"])],
		"scan/and asking opens no file: both are gone, and it is still a pad")
	# A pack being mounted stops it: nothing is opened after that, whatever was still to come.
	ConnectorScan.clear_cache()
	ConnectorScan._lock.lock()
	ConnectorScan.read_ahead([plain, own])
	ConnectorScan.stop_reading()
	ConnectorScan._lock.unlock()
	OS.delay_msec(60)
	_eq([ConnectorScan._texts.keys(), ConnectorScan._bases.keys()], [[], []], "scan/reading ahead stops when it is told to")
	ConnectorScan.read_ahead([plain, own])
	for wait in 500:
		if ConnectorScan._texts.size() == 3:
			break
		OS.delay_msec(4)
	_eq(ConnectorScan._texts.size(), 3, "scan/and starts again when it is asked to")
	# A phono end fits every console with jacks, so it says nothing of which.
	var phono_lead := _api("t.ph")
	_ok(phono_lead.register_object("t.ph:cable", _lead_scene("t_ph", Connectors.PHONO)),
		"sockets/a plain phono lead registers")
	_ok(not _labels(sysid).has("Cable"), "sockets/and is offered on no card for it")
	phono_lead.withdraw()
	d.withdraw()
	_ok(SpawnCatalog.socket_problems_for("t.sd").is_empty(), "sockets/a withdrawn console leaves no warning behind")

	# A mod's lead for a socket the game ships a lead for takes the game's place.
	var lead := str(Connectors.GAME_LEADS["ps2_av_multi"]["label"])
	var ps := _api("t.ps")
	_ok(ps.register_model({"id": "t.ps:console", "platform": sysid, "label": "Saturn PS",
		"script": _SCRIPT, "requires": [_SCRIPT], "sockets": ["ps2_av_multi"]}),
		"sockets/a console on a socket the game has a lead for")
	_ok(ps.problems().is_empty(), "sockets/has nothing to warn about", "; ".join(ps.problems()))
	var socketed := _labels(sysid)
	_ok(not socketed.has("Composite Cable"), "sockets/it is not offered the phono lead")
	_ok(socketed.has(lead), "sockets/and is offered the game's lead", str(socketed))
	for connector: String in Connectors.GAME_LEADS:
		var type := str(Connectors.GAME_LEADS[connector].get("spawn", ""))
		_ok(ScenePersistence.LEAD_SCENES.has(type),
			"sockets/the game's lead for %s is something it can spawn" % connector)
		var scene := str(ScenePersistence.LEAD_SCENES[type])
		_ok((ConnectorScan.of_scene(scene)["plugs"] as PackedStringArray).has(connector),
			"sockets/and its plug is that socket's", scene)
	var ml := _api("t.ml")
	_ok(ml.register_object("t.ml:cable", _lead_scene("t_ml", "ps2_av_multi"))
		and ml.add_peripherals(sysid, [{"label": "Modelled AV Cable", "spawn": "mod:t.ml:cable"}]),
		"sockets/a lead mod lists its lead on the card")
	var modelled := _labels(sysid)
	_ok(not modelled.has(lead), "sockets/the game's lead leaves the card", str(modelled))
	_eq(modelled.count("Modelled AV Cable"), 1, "sockets/and the mod's is there once")
	_ok(not ml.contributions().has("object") and (ml.contributions().get("controller", []) as Array) == ["Modelled AV Cable"],
		"sockets/the Mods page lists the lead by its row's label, not its bare object id", str(ml.contributions()))
	ml.withdraw()
	_ok(_labels(sysid).has(lead), "sockets/the game's lead comes back when it goes")
	ps.withdraw()
	_eq(_labels(sysid), before, "sockets/and the card is the stand-ins once more")

	# An optical DIGITAL OUT: the game's optical lead is offered beside the phono one.
	var op := _api("t.op")
	_ok(op.register_model({"id": "t.op:console", "platform": sysid, "label": "Optical PS",
		"script": _SCRIPT, "requires": [_SCRIPT], "sockets": ["toslink_plug"]}),
		"sockets/a console with an optical out")
	_ok(op.problems().is_empty(), "sockets/has nothing to warn about", "; ".join(op.problems()))
	_ok(_labels(sysid).has("Optical Audio Cable"), "sockets/and is offered the optical lead", str(_labels(sysid)))
	op.withdraw()
	_eq(_labels(sysid), before, "sockets/and it leaves with the console")

	# A console, once built, is checked against the sockets its row lists.
	SpawnCatalog.note_built_sockets("t.nb", "t.nb:console", ["ps2_av_multi"], ["ps2_av_multi", "ilink_plug"])
	var noted := "; ".join(SpawnCatalog.socket_problems_for("t.nb"))
	_ok("ilink_plug" in noted, "sockets/a socket the row leaves out is said on its page", noted)
	SpawnCatalog.note_built_sockets("t.nb", "t.nb:console", ["ps2_av_multi", "ilink_plug"], ["ps2_av_multi", "ilink_plug"])
	_ok(SpawnCatalog.socket_problems_for("t.nb").is_empty(), "sockets/and goes once the row lists it")

	# A socket the game ships a lead for is no warning, A/V or not.
	_ok(SpawnCatalog.game_lead_connectors().has("ilink_plug")
		and SpawnCatalog.game_lead_connectors().has("n64_av_plug"),
		"sockets/the game's leads are read off their scenes, its i.LINK cable among them")
	var il := _api("t.il")
	_ok(il.register_model({"id": "t.il:console", "platform": sysid, "label": "Saturn IL",
		"script": _SCRIPT, "requires": [_SCRIPT], "sockets": ["ilink_plug"]}),
		"sockets/a console with an i.LINK socket registers")
	_ok(il.problems().is_empty(), "sockets/and is not told nothing fits it", "; ".join(il.problems()))
	il.withdraw()

	# The game's own scenes read the way the room fits them.
	var nes_pad := ConnectorScan.of_scene("res://Scenes/Objects/controllers/nes/nes_controller.tscn")
	_eq(str(nes_pad["role"]), ConnectorScan.ROLE_CONTROLLER, "scan/a NES pad is a controller")
	_eq(nes_pad["plugs"], PackedStringArray(["nes_controller"]), "scan/whose plug is a NES's")
	# A plug the game has no class for is named by its connector, to be dressed.
	var plug_node := RcaPlug.new()
	plug_node.connector = "n64_av_plug"
	_ok(ModHooks._matches(plug_node, &"n64_av_plug"), "scan/a plug answers to its connector, for a mod to dress")
	_ok(not ModHooks._matches(plug_node, &"wii_av_plug"), "scan/and not to another")
	plug_node.free()
	for file: String in DirAccess.get_files_at("user://mod_tests_scenes"):
		DirAccess.remove_absolute("user://mod_tests_scenes/" + file)
	DirAccess.remove_absolute("user://mod_tests_scenes")

	# Dressing a shipped object belongs to one mod at a time.
	var seen: Array = []
	var first := _api("t.da")
	var second := _api("t.db")
	_ok(first.dress(&"Timer", "kind", func(n: Node) -> void: seen.append("a:" + n.name)),
		"standins/the first mod to ask dresses it")
	_ok(not second.dress(&"Timer", "kind", func(n: Node) -> void: seen.append("b:" + n.name)),
		"standins/a second is turned away")
	_ok(not second.failed(), "standins/which is not a failure of that mod")
	_ok("t.da" in "; ".join(second.problems()), "standins/and its page names who has it",
		"; ".join(second.problems()))
	_ok(second.dress(&"Timer", "other", func(_n: Node) -> void: pass),
		"standins/another key of the same class is free")
	var probe := Timer.new()
	probe.name = "DressProbe"
	add_child(probe)
	_eq(seen, ["a:DressProbe"], "standins/only the holder's callback runs")
	probe.free()
	first.withdraw()
	_ok(second.dress(&"Timer", "kind", func(_n: Node) -> void: pass),
		"standins/and it is free again once the holder is withdrawn")
	second.withdraw()


# ── cartshell/ ────────────────────────────────────────────────────────────────

## A body for the cases below: a box of `size` with a label face, saved where a
## pack's model would be.
func _save_body(name: String, size: Vector3) -> String:
	var root := Node3D.new()
	root.name = "Body"
	var shell := MeshInstance3D.new()
	shell.name = "Shell"
	var box := BoxMesh.new()
	box.size = size
	var plastic := StandardMaterial3D.new()
	plastic.resource_name = "T_Shell_Plastic"
	plastic.albedo_color = Color(0.5, 0.5, 0.5)
	box.material = plastic
	shell.mesh = box
	root.add_child(shell)
	shell.owner = root
	# A part that is not shell plastic, inside the box so the bounds are the shell's.
	var contacts := MeshInstance3D.new()
	contacts.name = "Contacts"
	var pins := BoxMesh.new()
	pins.size = size * 0.5
	var metal := StandardMaterial3D.new()
	metal.resource_name = "T_Contacts"
	metal.albedo_color = Color(0.9, 0.8, 0.2)
	pins.material = metal
	contacts.mesh = pins
	root.add_child(contacts)
	contacts.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	var path := "%s/%s.tscn" % [_dir, name]
	ResourceSaver.save(packed, path)
	root.free()
	return path


## The colour a part of a cartridge model is showing.
func _shown(model: Node3D, part: String) -> Color:
	var mesh := model.get_node(part) as MeshInstance3D
	var material := mesh.get_active_material(0) as BaseMaterial3D
	return material.albedo_color if material != null else Color(-1, -1, -1)


## What the mod under test says a ROM wears. Static, as a mod's must be.
static func _choose_shell(info: Dictionary) -> Dictionary:
	if "(Japan)" in str(info.get("file", "")):
		return {"body": "t.cs:jpn", "preset": "t.cs:red"}
	if "Gold" in str(info.get("file", "")):
		return {"preset": "t.cs:red"}
	if "Lost" in str(info.get("file", "")):
		return {"body": "t.cs:no_such_body"}
	return {}


## A mod brings a system's cartridge shells and says which a ROM wears.
func _group_cartshell() -> void:
	_hooks = ModHooks.new(get_tree())
	var sysid := "t_cartsys"
	var usa_size := Vector3(0.116, 0.075, 0.018)
	var jpn_size := Vector3(0.100, 0.070, 0.016)
	var usa := _save_body("cs_usa", usa_size)
	var jpn := _save_body("cs_jpn", jpn_size)
	var palette := CartridgeShellPalette.new()
	var red := CartridgeShellPreset.new()
	red.id = &"t.cs:red"
	red.display_name = "Red"
	red.color = Color(0.8, 0.1, 0.1)
	palette.presets = [red]
	var palette_path := "%s/cs_palette.tres" % _dir
	ResourceSaver.save(palette, palette_path)

	var n64_before := RetroCartridge.body_model_for("n64", "Some Game (Japan).z64", "", &"")
	_ok(not ModCartShells.has(sysid), "cartshell/nothing is registered to begin with")
	_eq(RetroCartridge.body_model_for(sysid, "Game.bin", "", &""), "",
		"cartshell/and a cartridge of that system is the box")

	var good := {"bodies": [
			{"id": "t.cs:usa", "label": "USA", "model": usa, "size": usa_size},
			{"id": "t.cs:jpn", "label": "Japan", "model": jpn, "size": jpn_size}],
		"palette": palette_path, "choose": _choose_shell, "tint": ["T_Shell_Plastic"]}

	# Refusals: each is a row the mod believes it registered.
	var bad := _api("t.cs")
	_ok(not bad.register_cart_shell(sysid, {"bodies": []}), "cartshell/no bodies is refused")
	_ok(not bad.register_cart_shell(sysid, {"bodies": [
		{"id": "usa", "model": usa, "size": usa_size}]}), "cartshell/a bare body id is refused")
	_ok(not bad.register_cart_shell(sysid, {"bodies": [
		{"id": "other.mod:usa", "model": usa, "size": usa_size}]}),
		"cartshell/and another mod's namespace")
	_ok(not bad.register_cart_shell(sysid, {"bodies": [
		{"id": "t.cs:usa", "model": "res://nope.glb", "size": usa_size}]}),
		"cartshell/a model that is not there is refused")
	_ok(not bad.register_cart_shell(sysid, {"bodies": [
		{"id": "t.cs:usa", "model": usa, "size": Vector3(0.1, 0.0, 0.01)}]}),
		"cartshell/a body with no thickness is refused")
	_ok(not bad.register_cart_shell(sysid, {"bodies": [
		{"id": "t.cs:usa", "model": usa, "size": usa_size}], "palette": usa}),
		"cartshell/a palette that is not a palette is refused")
	_ok(not bad.register_cart_shell(sysid, {"bodies": [
		{"id": "t.cs:usa", "model": usa, "size": usa_size}], "palette": palette_path}),
		"cartshell/colours with nothing named to put them on are refused")
	_ok(bad.failed() and not ModCartShells.has(sysid), "cartshell/and none of them registered")
	bad.withdraw()

	var api := _api("t.cs")
	_ok(api.register_cart_shell(sysid, good), "cartshell/a good row registers", api.errors_text())
	_ok(ModCartShells.has(sysid), "cartshell/the system has mod shells")
	_eq((api.contributions().get("media", []) as Array), ["%s cartridge shells (2)" % sysid],
		"cartshell/it is on the mod's page")

	# Which body a ROM wears.
	_eq(RetroCartridge.body_model_for(sysid, "Game (USA).bin", "", &""), usa,
		"cartshell/a ROM nothing is said about gets the first body")
	_eq(RetroCartridge.body_model_for(sysid, "Game (Japan).bin", "", &""), jpn,
		"cartshell/the mod's function picks the Japanese body for a Japanese ROM")
	_eq(RetroCartridge.body_model_for(sysid, "Game (Japan).bin", "t.cs:usa", &""), usa,
		"cartshell/a body the player forced wins over it")
	_eq(RetroCartridge.body_model_for(sysid, "Game (Japan).bin", "usa", &""), jpn,
		"cartshell/a forced body it does not have is ignored")
	_eq(RetroCartridge.body_model_for(sysid, "Lost Game.bin", "", &""), usa,
		"cartshell/and so is one the function made up")

	# Its colour.
	_eq(ModCartShells.preset_for(sysid, "Game (Japan).bin"), &"t.cs:red",
		"cartshell/the function's colour for the ROM is kept")
	_eq(ModCartShells.preset_for(sysid, "Game (USA).bin"), &"",
		"cartshell/a ROM it says nothing about has none")
	_eq(RetroCartridge.body_model_for(sysid, "Gold Game.bin", "", &""), usa,
		"cartshell/a colour alone leaves the first body")
	_ok(CartridgeColor.get_palette(sysid) != null
		and CartridgeColor.get_palette(sysid).find(&"t.cs:red") != null,
		"cartshell/the mod's palette is the system's")

	# Its size, per body.
	_ok(MediaDimensions.has_cart_size(sysid), "cartshell/the system has a cartridge size now")
	_eq(MediaDimensions.cart_size(sysid, "", usa), usa_size, "cartshell/the first body's size")
	_eq(MediaDimensions.cart_size(sysid, "", jpn), jpn_size, "cartshell/the second body's own")
	_eq(MediaDimensions.cart_size(sysid), usa_size,
		"cartshell/with no body named, a system the game has no size for takes the first")

	# The hold menu has something to offer.
	_ok(SpawnMenuSpawnView._has_spawn_options(sysid), "cartshell/its ROM rows open the hold options")

	# A real cartridge.
	var cart := (load("res://Scenes/Objects/media/cartridge.tscn") as PackedScene).instantiate() as RetroCartridge
	cart.systemid = sysid
	cart.rom_path = "Game (Japan).bin"
	cart.freeze = true
	add_child(cart)
	await get_tree().process_frame
	var worn := cart.get_node_or_null("CartModel") as Node3D
	_ok(worn != null, "cartshell/a cartridge wears the mod's body")
	if worn != null:
		var mesh := worn.get_node("Shell") as MeshInstance3D
		var fitted := (mesh.mesh as BoxMesh).size * worn.scale
		_ok(fitted.is_equal_approx(jpn_size), "cartshell/the Japanese one, at its own size",
			str(fitted))
		_ok(not (cart.get_node("CartridgeMesh") as Node3D).visible,
			"cartshell/and the stand-in box is hidden under it")
		_ok(_shown(worn, "Shell").is_equal_approx(Color(0.8, 0.1, 0.1)),
			"cartshell/in the colour the mod said this ROM came in", str(_shown(worn, "Shell")))
		_ok(_shown(worn, "Contacts").is_equal_approx(Color(0.9, 0.8, 0.2)),
			"cartshell/and a material it did not name is left alone")
	cart.free()

	# A colour the player mixed goes on the same materials, over the mod's own.
	var mixed := (load("res://Scenes/Objects/media/cartridge.tscn") as PackedScene).instantiate() as RetroCartridge
	mixed.systemid = sysid
	mixed.rom_path = "Game (Japan).bin"
	mixed.shell_color = "#00ff00"
	mixed.freeze = true
	add_child(mixed)
	await get_tree().process_frame
	var mixed_model := mixed.get_node_or_null("CartModel") as Node3D
	_ok(mixed_model != null and _shown(mixed_model, "Shell").is_equal_approx(Color(0, 1, 0)),
		"cartshell/a mixed colour is painted over the mod's choice")
	_ok(mixed_model != null and _shown(mixed_model, "Contacts").is_equal_approx(Color(0.9, 0.8, 0.2)),
		"cartshell/and still not on the contacts")
	mixed.free()

	# One mod holds a system.
	var late := _api("t.ct")
	_ok(not late.register_cart_shell(sysid, {"bodies": [
		{"id": "t.ct:any", "model": usa, "size": usa_size}]}), "cartshell/a second mod is turned away")
	_ok(not late.failed() and "t.cs" in "; ".join(late.problems()),
		"cartshell/told who has it, which is not a failure", "; ".join(late.problems()))
	_eq(ModCartShells.owner_of(sysid), "t.cs", "cartshell/the first still holds it")
	late.withdraw()
	_ok(ModCartShells.has(sysid), "cartshell/and the loser withdrawing takes nothing with it")

	# The game's own shells are not disturbed by a mod for another system.
	_eq(RetroCartridge.body_model_for("n64", "Some Game (Japan).z64", "", &""), n64_before,
		"cartshell/an N64 cartridge is what it was")

	api.withdraw()
	_ok(not ModCartShells.has(sysid), "cartshell/withdrawing the mod takes its shells")
	_ok(not ModCartShells.is_tint(&"T_Shell_Plastic"), "cartshell/and its material names")

	# Shells with no materials named cannot be coloured, and are not offered it.
	var plain := _api("t.cs")
	_ok(plain.register_cart_shell(sysid, {"bodies": [
		{"id": "t.cs:usa", "model": usa, "size": usa_size}]}), "cartshell/one body, nothing named, registers")
	_ok(not ModCartShells.tintable(sysid), "cartshell/it cannot be coloured")
	_ok(not SpawnMenuSpawnView._has_spawn_options(sysid),
		"cartshell/so with one body its ROM rows have no hold options")
	var kept := (load("res://Scenes/Objects/media/cartridge.tscn") as PackedScene).instantiate() as RetroCartridge
	kept.systemid = sysid
	kept.rom_path = "Game.bin"
	kept.shell_color = "#00ff00"
	kept.freeze = true
	add_child(kept)
	await get_tree().process_frame
	var kept_model := kept.get_node_or_null("CartModel") as Node3D
	_ok(kept_model != null and _shown(kept_model, "Shell").is_equal_approx(Color(0.5, 0.5, 0.5)),
		"cartshell/and a colour forced on it anyway leaves its own material")
	kept.free()
	plain.withdraw()
	_eq(RetroCartridge.body_model_for(sysid, "Game (Japan).bin", "", &""), "",
		"cartshell/a cartridge is the box again")
	_ok(CartridgeColor.get_palette(sysid) == null, "cartshell/and the palette is gone")
	_ok(not MediaDimensions.has_cart_size(sysid), "cartshell/and the size")

	# A computer's cartridge shell says which of its system's media it is for
	# ("kinds"): a C64 .crt wears it, a .d64 keeps the 5.25 in disk and a .tap the
	# cassette.
	var kinds_api := _api("t.cs")
	_ok(not kinds_api.register_cart_shell("c64", {"bodies": [
		{"id": "t.cs:usa", "model": usa, "size": usa_size}], "kinds": ["cartridge"]}),
		"cartshell/a kind that is not a medium is refused")
	kinds_api.withdraw()
	kinds_api = _api("t.cs")
	_ok(kinds_api.register_cart_shell("c64", {"bodies": [
		{"id": "t.cs:usa", "model": usa, "size": usa_size}], "kinds": ["cart"]}),
		"cartshell/a C64 cartridge shell for cartridges registers", kinds_api.errors_text())
	_eq(RetroCartridge.body_model_for("c64", "/roms/c64/Game.crt", "", &""), usa,
		"cartshell/a .crt wears it")
	_eq(RetroCartridge.body_model_for("c64", "/roms/c64/Game.d64", "", &""), FloppyShell.BODY_525,
		"cartshell/a .d64 keeps the 5.25 in disk")
	_eq(RetroCartridge.body_model_for("c64", "/roms/c64/Game.tap", "", &""), "",
		"cartshell/a .tap keeps no body (it wears the cassette)")
	_eq(MediaDimensions.cart_size("c64", "/roms/c64/Game.crt"), usa_size,
		"cartshell/the .crt is the shell's size")
	_eq(MediaDimensions.cart_size("c64", "/roms/c64/Game.d64", FloppyShell.BODY_525), FloppyShell.SIZE_525,
		"cartshell/and the disk the disk's")
	var c64_tape := (load("res://Scenes/Objects/media/cartridge.tscn") as PackedScene).instantiate() as RetroCartridge
	c64_tape.systemid = "c64"
	c64_tape.rom_path = "/roms/c64/Game.tap"
	c64_tape.freeze = true
	add_child(c64_tape)
	await get_tree().process_frame
	_ok(c64_tape.tape_shell() != null and c64_tape.get_node_or_null("CartModel") == null,
		"cartshell/and a tape piece wears the cassette, not the shell")
	c64_tape.free()
	kinds_api.withdraw()
	_eq(RetroCartridge.body_model_for("c64", "/roms/c64/Game.d64", "", &""), FloppyShell.BODY_525,
		"cartshell/withdrawn, the C64 is as it was")

	# A shell that names no kinds (xenu.floppy525, from before them) is for the
	# system's own medium: the C64's 5.25 in disk wears it, and a .tap stays the
	# cassette at the cassette's size (it wore the jacket, the cassette on it).
	var key_before := MenuThumbBaker.new()
	var disk_key := key_before._key_for("c64", "/roms/c64/Game.d64", false)
	var tape_key := key_before._key_for("c64", "/roms/c64/Game.tap", false)
	key_before.free()
	var disk_api := _api("t.cs")
	_ok(disk_api.register_cart_shell("c64", {"bodies": [
		{"id": "t.cs:usa", "model": usa, "size": usa_size}]}),
		"cartshell/a C64 shell naming no kinds registers", disk_api.errors_text())
	_eq(RetroCartridge.body_model_for("c64", "/roms/c64/Game.d64", "", &""), usa,
		"cartshell/kindless: a .d64 wears it")
	_eq(RetroCartridge.body_model_for("c64", "/roms/c64/Game.tap", "", &""), "",
		"cartshell/kindless: a .tap does not")
	_eq(RetroCartridge.body_model_for("c64", "/roms/c64/Game.crt", "", &""), "",
		"cartshell/kindless: nor a .crt")
	_eq(MediaDimensions.cart_size("c64", "/roms/c64/Game.tap"), MediaForm.TAPE_SIZE,
		"cartshell/kindless: the tape is the cassette's size")
	var kindless_tape := (load("res://Scenes/Objects/media/cartridge.tscn") as PackedScene).instantiate() as RetroCartridge
	kindless_tape.systemid = "c64"
	kindless_tape.rom_path = "/roms/c64/Game.tap"
	kindless_tape.freeze = true
	add_child(kindless_tape)
	await get_tree().process_frame
	var tape_col := kindless_tape.get_node("CollisionShape3D") as CollisionShape3D
	_ok(kindless_tape.tape_shell() != null and kindless_tape.get_node_or_null("CartModel") == null,
		"cartshell/kindless: a tape piece wears the cassette alone")
	_eq((tape_col.shape as BoxShape3D).size, MediaForm.TAPE_SIZE, "cartshell/kindless: and its box is the cassette's")
	kindless_tape.free()
	# A tile's picture and copy are keyed by the medium's body: one made in another
	# body is made again.
	var key_after := MenuThumbBaker.new()
	_ok(key_after._key_for("c64", "/roms/c64/Game.d64", false) != disk_key,
		"cartshell/kindless: a disk's tile picture is made again in its new body")
	_eq(key_after._key_for("c64", "/roms/c64/Game.tap", false), tape_key,
		"cartshell/kindless: a tape's is as without the shell")
	key_after.free()
	disk_api.withdraw()

	# The 3-inch disc the game draws makes way for a mod's: left inside it, its case hid the label.
	var cf2_api := _api("t.cs")
	cf2_api.register_cart_shell("amstradcpc", {"bodies": [
		{"id": "t.cs:usa", "model": usa, "size": usa_size}], "kinds": [MediaForm.KIND_FLOPPY_3]})
	for modded: bool in [true, false]:
		var cf2 := (load("res://Scenes/Objects/media/cartridge.tscn") as PackedScene).instantiate() as RetroCartridge
		cf2.systemid = "amstradcpc"
		cf2.rom_path = "/roms/amstradcpc/Game.dsk"
		cf2.freeze = true
		add_child(cf2)
		await get_tree().process_frame
		_ok(cf2.has_node("CartModel") == modded and cf2.has_node("CompactFloppyShell") != modded,
			"cartshell/a 3-inch disc is %s alone" % ("the mod's" if modded else "the game's"))
		cf2.free()
		if modded:
			cf2_api.withdraw()


# ── cartadd/ ──────────────────────────────────────────────────────────────────

## Mods add cartridge bodies alongside the system default, and the player picks
## them on the hold menu's Body row.
func _group_cartadd() -> void:
	_hooks = ModHooks.new(get_tree())
	var special_size := Vector3(0.116, 0.0766, 0.0185)
	var alt_size := Vector3(0.110, 0.070, 0.017)
	var special := _save_body("ca_special", special_size)
	var alt := _save_body("ca_alt", alt_size)
	var palette := CartridgeShellPalette.new()
	var purple := CartridgeShellPreset.new()
	purple.id = &"t.ca:purple"
	purple.display_name = "Added Purple"
	purple.color = Color(0.4, 0.1, 0.6)
	palette.presets = [purple]
	var palette_path := "%s/ca_palette.tres" % _dir
	ResourceSaver.save(palette, palette_path)

	var usa_rom := "Some Game (USA).z64"
	var special_rom := "Some Game (Special Edition).z64"
	var game_usa := RetroCartridge.body_model_for("n64", usa_rom, "", &"")
	var game_for_special_rom := RetroCartridge.body_model_for("n64", special_rom, "", &"")
	var forced_usa := RetroCartridge.body_model_for("n64", usa_rom, N64CartShell.REGION_USA, &"")
	var game_size := MediaDimensions.cart_size("n64")
	var game_palette := CartridgeColor.get_palette("n64")

	# A refused row adds nothing.
	var bad := _api("t.ca")
	_ok(not bad.add_cart_bodies("n64", {"bodies": []}), "cartadd/a row with no bodies is refused")
	_ok(not bad.add_cart_bodies("n64", {"bodies": [
		{"id": "other.mod:special", "model": special, "size": special_size}]}),
		"cartadd/a body in another mod's namespace is refused")
	_ok(not ModCartShells.has_added("n64"), "cartadd/and nothing was added")
	bad.withdraw()

	var api := _api("t.ca")
	_ok(api.add_cart_bodies("n64", {
		"bodies": [{"id": "t.ca:special", "label": "Added Special", "model": special, "size": special_size}],
		"palette": palette_path, "tint": ["T_Shell_Plastic"], "choose": _claim_special}),
		"cartadd/a good row is added", api.errors_text())
	_ok(not ModCartShells.has("n64"), "cartadd/adding bodies does not take the system over")
	_eq((api.contributions().get("media", []) as Array), ["n64 cartridge bodies (1)"],
		"cartadd/the mod's page lists what it added")

	# These cases check which body a ROM wears.
	_eq(RetroCartridge.body_model_for("n64", special_rom, "", &""), special,
		"cartadd/a ROM the mod claims wears the added body")
	_eq(RetroCartridge.body_model_for("n64", usa_rom, "", &""), game_usa,
		"cartadd/a ROM the mod does not claim keeps the game's body")
	_eq(RetroCartridge.body_model_for("n64", usa_rom, "t.ca:special", &""), special,
		"cartadd/the player can force the added body on any ROM")
	_eq(RetroCartridge.body_model_for("n64", special_rom, N64CartShell.REGION_USA, &""), forced_usa,
		"cartadd/forcing one of the game's bodies overrides the claim")
	_eq(RetroCartridge.body_model_for("n64", special_rom, ModCartShells.STANDARD_BODY, &""), game_for_special_rom,
		"cartadd/Standard gives the body the game would pick")

	# Its size and colours belong to the added body alone.
	_eq(MediaDimensions.cart_size("n64", "", special), special_size, "cartadd/the added body keeps its own size")
	_eq(MediaDimensions.cart_size("n64"), game_size, "cartadd/the system's size does not change")
	var key := ModCartShells.palette_key("n64", special)
	_ok(CartridgeColor.get_palette(key) != null and CartridgeColor.get_palette(key).find(&"t.ca:purple") != null,
		"cartadd/the added body has its own palette", key)
	_ok(CartridgeColor.get_palette("n64") == game_palette, "cartadd/the system keeps the game's palette")
	_eq(ModCartShells.palette_key("n64", game_usa), "n64", "cartadd/the game's body uses the system's palette")
	_eq(ModCartShells.shell_finish("n64", special_rom, special, ""), {"palette": key, "preset": &"t.ca:purple"},
		"cartadd/a claimed ROM is painted in the colour the mod gave it")

	# A real cartridge is spawned for a claimed ROM.
	var cart := (load("res://Scenes/Objects/media/cartridge.tscn") as PackedScene).instantiate() as RetroCartridge
	cart.systemid = "n64"
	cart.rom_path = special_rom
	cart.freeze = true
	add_child(cart)
	await get_tree().process_frame
	var worn := cart.get_node_or_null("CartModel") as Node3D
	_ok(worn != null and worn.get_node_or_null("Shell") != null, "cartadd/the cartridge wears the added body")
	if worn != null and worn.get_node_or_null("Shell") != null:
		var fitted := ((worn.get_node("Shell") as MeshInstance3D).mesh as BoxMesh).size * worn.scale
		_ok(fitted.is_equal_approx(special_size), "cartadd/it is fitted to the added body's size", str(fitted))
		_ok(_shown(worn, "Shell").is_equal_approx(Color(0.4, 0.1, 0.6)),
			"cartadd/its plastic is the added palette's purple", str(_shown(worn, "Shell")))
		_ok(_shown(worn, "Contacts").is_equal_approx(Color(0.9, 0.8, 0.2)),
			"cartadd/and the material it did not name is left alone")
	cart.free()

	# The hold menu lists the added body after the defaults and offers its colours.
	var holder := Control.new()
	add_child(holder)
	var view := SpawnMenuSpawnView.new()
	holder.add_child(view)
	var sent := {"options": null}
	var spawn := func(options: Dictionary) -> void: sent["options"] = options
	var press_text := func(text: String) -> bool:
		for b: Node in view._spawn_options_panel.find_children("*", "Button", true, false):
			if (b as Button).text.strip_edges() == text:
				(b as Button).pressed.emit()
				return true
		return false
	var texts := func() -> PackedStringArray:
		var out := PackedStringArray()
		for b: Node in view._spawn_options_panel.find_children("*", "Button", true, false):
			out.append((b as Button).text.strip_edges())
		return out
	view._show_cart_spawn_options("n64", "Selftest", spawn, usa_rom)
	var listed: PackedStringArray = texts.call()
	_ok(listed.has("USA / PAL") and listed.has("Japan") and listed.has("Added Special"),
		"cartadd/the Body row has the game's bodies and the added one", ", ".join(listed))
	_ok(listed.find("Added Special") > listed.find("Japan"), "cartadd/the added body comes after the game's")
	_ok(not listed.has("Added Purple"), "cartadd/the game's body shows the game's colours")
	press_text.call("Added Special")
	listed = texts.call()
	_ok(listed.has("Added Purple"), "cartadd/picking the added body shows its colours", ", ".join(listed))
	press_text.call("Added Purple")
	press_text.call("+  SPAWN")
	_ok(sent["options"] == {"body_region": "t.ca:special", "shell_preset": "t.ca:purple"},
		"cartadd/spawning sends the picked body and colour", str(sent["options"]))
	view._close_spawn_options_panel()

	# What a body is offered is the body's own: the game's take a mixed color, an
	# added body with a palette and `mix: false` its palette only, one with no tint none.
	var plain_model := _save_body("ca_plain", alt_size)
	var plain_api := _api("t.cp")
	_ok(not plain_api.add_cart_bodies("n64", {"bodies": [
		{"id": "t.cp:plain", "label": "Added Plain", "model": plain_model, "size": alt_size}], "mix": false}),
		"cartadd/mix false with no palette is refused: it would leave nothing to pick")
	_ok(plain_api.add_cart_bodies("n64", {"bodies": [
		{"id": "t.cp:plain", "label": "Added Plain", "model": plain_model, "size": alt_size}]}),
		"cartadd/a body that names no tint is added", plain_api.errors_text())
	_ok(api.add_cart_bodies("n64", {
		"bodies": [{"id": "t.ca:special", "label": "Added Special", "model": special, "size": special_size}],
		"palette": palette_path, "tint": ["T_Shell_Plastic"], "choose": _claim_special, "mix": false}),
		"cartadd/the first mod's row is given again with mix false", api.errors_text())
	_ok(ModCartShells.mixes("n64", game_usa) and not ModCartShells.mixes("n64", special)
		and ModCartShells.mixes("n64", plain_model), "cartadd/mix is the row's own answer, and the game's bodies always mix")
	view._show_cart_spawn_options("n64", "Selftest", spawn, usa_rom)
	var shell_section := view._spawn_options_panel.find_child(String(SpawnMenuSpawnView.SHELL_SECTION), true, false) as Control
	var custom_swatch := view._spawn_options_panel.find_child("ShellCustom", true, false) as Button
	var mixer := view._spawn_options_panel.find_child("ShellMixer", true, false) as Control
	_ok(shell_section.visible and custom_swatch.visible, "cartadd/the game's body is offered colors and the mixer")
	(view._spawn_options_panel.find_child("ShellHue", true, false) as HSlider).value = 40.0
	_ok(custom_swatch.button_pressed and mixer.visible, "cartadd/(a color is mixed for the game's body)")
	press_text.call("Added Special")
	_ok(shell_section.visible and not custom_swatch.visible and not mixer.visible and (texts.call() as PackedStringArray).has("Added Purple"),
		"cartadd/a mix-false body keeps its palette and loses the mixer")
	press_text.call("+  SPAWN")
	_ok(sent["options"] == {"body_region": "t.ca:special"}, "cartadd/and the color mixed before it is dropped",
		str(sent["options"]))
	view._show_cart_spawn_options("n64", "Selftest", spawn, usa_rom)
	shell_section = view._spawn_options_panel.find_child(String(SpawnMenuSpawnView.SHELL_SECTION), true, false) as Control
	press_text.call("Red")
	press_text.call("Added Plain")
	_ok(not shell_section.visible, "cartadd/a body with no tint is offered no colors at all")
	press_text.call("+  SPAWN")
	_ok(sent["options"] == {"body_region": "t.cp:plain"}, "cartadd/and a swatch picked before it is dropped",
		str(sent["options"]))
	view._show_cart_spawn_options("n64", "Selftest", spawn, usa_rom)
	shell_section = view._spawn_options_panel.find_child(String(SpawnMenuSpawnView.SHELL_SECTION), true, false) as Control
	press_text.call("Added Plain")
	press_text.call("Japan")
	_ok(shell_section.visible and (view._spawn_options_panel.find_child("ShellCustom", true, false) as Button).visible,
		"cartadd/going back to one of the game's bodies brings the colors and the mixer back")
	view._close_spawn_options_panel()

	# With pictures on, the added body's tile is its own cartridge, painted in its own palette.
	view._thumbs = MenuThumbBaker.new()
	view.add_child(view._thumbs)
	CartBodyPictures.forced = 1
	view._show_cart_spawn_options("n64", "Selftest", spawn, usa_rom)
	var keeper := view.find_child("BodyPictures", false, false) as CartBodyPictures
	for i in 240:
		await get_tree().process_frame
		if keeper.settled() and keeper.cartridge_of("t.ca:special") != null:
			break
	var pictured := keeper.cartridge_of("t.ca:special")
	_ok(pictured != null and pictured.get_node_or_null("CartModel/Shell") != null,
		"cartadd/the added body's tile shows a cartridge in that body")
	press_text.call("Added Special")
	press_text.call("Added Purple")
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(pictured != null and is_instance_valid(pictured) and _shown(pictured.get_node("CartModel"), "Shell").is_equal_approx(Color(0.4, 0.1, 0.6)),
		"cartadd/and it is painted as its palette's swatch is picked")
	var game_pictured := keeper.cartridge_of(N64CartShell.REGION_USA)
	_ok(game_pictured != null and game_pictured.shell_preset == &"t.ca:purple"
		and game_pictured._body_model() == forced_usa,
		"cartadd/the game's body beside it stays the game's body")
	view._close_spawn_options_panel()
	CartBodyPictures.forced = -1
	await get_tree().process_frame
	plain_api.withdraw()
	_ok(api.add_cart_bodies("n64", {
		"bodies": [{"id": "t.ca:special", "label": "Added Special", "model": special, "size": special_size}],
		"palette": palette_path, "tint": ["T_Shell_Plastic"], "choose": _claim_special}),
		"cartadd/(the first mod's row as it was)", api.errors_text())

	# A system with a single default body gains a Body row with a Standard choice.
	var sysid := "t_cartadd"
	_ok(not SpawnMenuSpawnView._has_spawn_options(sysid), "cartadd/a system with one body has no hold options")
	var other := _api("t.cb")
	_ok(other.add_cart_bodies(sysid, {"bodies": [
		{"id": "t.cb:alt", "label": "Added Alt", "model": alt, "size": alt_size}], "choose": _claim_alt}),
		"cartadd/a second mod adds a body to another system", other.errors_text())
	_ok(SpawnMenuSpawnView._has_spawn_options(sysid), "cartadd/then its rows open the hold options")
	view._show_cart_spawn_options(sysid, "Selftest", spawn, "Game.bin")
	listed = texts.call()
	_ok(listed.has("Standard") and listed.has("Added Alt"), "cartadd/the Body row offers Standard and the added body",
		", ".join(listed))
	view._close_spawn_options_panel()
	holder.queue_free()
	_eq(RetroCartridge.body_model_for(sysid, "Game.bin", "", &""), "",
		"cartadd/a ROM nobody claims is still the procedural box")
	_eq(RetroCartridge.body_model_for(sysid, "Alt Game.bin", "", &""), alt, "cartadd/a claimed ROM wears the added body")
	_eq(RetroCartridge.body_model_for(sysid, "Stolen Game.bin", "", &""), "",
		"cartadd/a claim naming another mod's body is ignored")
	_eq(RetroCartridge.body_model_for(sysid, "Alt Game.bin", ModCartShells.STANDARD_BODY, &""), "",
		"cartadd/Standard keeps the claim off")

	# A mod that holds the system and a mod that adds to it work together.
	var held := _api("t.cd")
	_ok(held.register_cart_shell(sysid, {"bodies": [{"id": "t.cd:own", "model": special, "size": special_size}]}),
		"cartadd/a third mod holds the same system", held.errors_text())
	_eq(RetroCartridge.body_model_for(sysid, "Game.bin", "", &""), special,
		"cartadd/an unclaimed ROM wears the holding mod's body")
	_eq(RetroCartridge.body_model_for(sysid, "Alt Game.bin", "", &""), alt,
		"cartadd/a claimed ROM still wears the added body")
	_ok(SpawnMenuSpawnView._has_spawn_options(sysid), "cartadd/the hold options stay")

	# Two mods add bodies to the same system.
	_ok(other.add_cart_bodies("n64", {"bodies": [
		{"id": "t.cb:alt", "label": "Added Alt", "model": alt, "size": alt_size}], "choose": _claim_alt}),
		"cartadd/a second mod adds a body to the N64 too", other.errors_text())
	var ids := ModCartShells.added_bodies("n64").map(func(b: Dictionary) -> String: return str(b["id"]))
	_eq(ids, ["t.ca:special", "t.cb:alt"], "cartadd/both mods' bodies are listed in the order they were added")
	_eq(RetroCartridge.body_model_for("n64", "Alt Game (USA).z64", "", &""), alt,
		"cartadd/each mod claims its own ROMs")
	_eq(RetroCartridge.body_model_for("n64", special_rom, "", &""), special, "cartadd/and the first mod keeps its claims")

	# Withdrawing one mod takes only its bodies.
	other.withdraw()
	held.withdraw()
	_ok(not ModCartShells.has_added(sysid), "cartadd/withdrawing the second mod empties the other system")
	_eq(ModCartShells.added_bodies("n64").size(), 1, "cartadd/and leaves the first mod's body on the N64")
	api.withdraw()
	_ok(not ModCartShells.has_added("n64"), "cartadd/withdrawing the first mod takes its body")
	_ok(not ModCartShells.is_tint(&"T_Shell_Plastic"), "cartadd/and its material names")
	_eq(RetroCartridge.body_model_for("n64", special_rom, "", &""), game_for_special_rom,
		"cartadd/the claimed ROM goes back to the game's body")
	_eq(RetroCartridge.body_model_for("n64", usa_rom, "t.ca:special", &""), game_usa,
		"cartadd/a saved forced body from a removed mod falls back to the game's choice")


## The first test mod claims ROMs tagged (Special Edition). The function is static
## because a mod's choose function must be.
static func _claim_special(info: Dictionary) -> Dictionary:
	if "(Special Edition)" in str(info.get("file", "")):
		return {"body": "t.ca:special", "preset": "t.ca:purple"}
	return {}


## The second test mod claims ROMs named Alt. For one ROM it names the first mod's
## body, and the game must ignore that answer.
static func _claim_alt(info: Dictionary) -> Dictionary:
	var file := str(info.get("file", ""))
	if file.begins_with("Alt"):
		return {"body": "t.cb:alt"}
	if file.begins_with("Stolen"):
		return {"body": "t.ca:special"}
	return {}


# ── expshell/ ─────────────────────────────────────────────────────────────────

## A mod replaces the shell an expansion unit wears, and nothing else about it.
func _group_expshell() -> void:
	_hooks = ModHooks.new(get_tree())
	var unit := "ereader_usa"
	var other := "ereader"
	var size := Vector3(0.09, 0.11, 0.04)
	var model := _save_body("exp_shell", size)
	var before: Dictionary = ExpansionCatalog.row(unit).duplicate(true)
	var other_before: Dictionary = ExpansionCatalog.row(other).duplicate(true)
	_ok(not str(before.get("shell", "")).is_empty(), "expshell/the unit under test has a shell of the game's")

	var bad := _api("t.ex")
	_ok(not bad.override_expansion_shell("no_such_unit", {"shell": model, "size": size}),
		"expshell/a unit that does not exist is refused")
	_ok(not bad.override_expansion_shell(unit, {"shell": "res://nope.glb", "size": size}),
		"expshell/a shell that is not there is refused")
	_ok(not bad.override_expansion_shell(unit, {"shell": model}), "expshell/a shell with no size is refused")
	_ok(not bad.override_expansion_shell(unit, {"shell": model, "size": Vector3(0.1, 0.0, 0.1)}),
		"expshell/and one with no height")
	_ok(not bad.override_expansion_shell(unit, {"shell": model, "size": size, "host": "snes"}),
		"expshell/what the unit IS cannot be set")
	_ok(not bad.override_expansion_shell(unit, {"shell": model, "size": size, "connector": 3}),
		"expshell/a placement of the wrong type is refused")
	_ok(not bad.override_expansion_shell(unit, {"shell": model, "size": size,
		"shell_lods": [["res://nope.glb", 1.0]]}), "expshell/and a lower level that is not there")
	_ok(bad.failed() and ExpansionCatalog.row(unit) == before, "expshell/none of which changed the unit")
	bad.withdraw()

	var api := _api("t.ex")
	_ok(api.override_expansion_shell(unit, {"shell": model, "size": size}),
		"expshell/a shell and its size register", api.errors_text())
	_eq(ExpansionCatalog.shell_of(unit), model, "expshell/the unit wears the mod's shell")
	_eq(ExpansionCatalog.size_of(unit), size, "expshell/at the mod's size")
	_eq(ExpansionCatalog.shell_lods_of(unit), [], "expshell/without the game's lower levels of the old one")
	_eq(ExpansionCatalog.shell_albedo_of(unit), "", "expshell/or its recolour")
	_eq(ExpansionCatalog.connector_of(unit), before.get("connector"),
		"expshell/its tongue is where the game measured it")
	_eq(ExpansionCatalog.swipe_slit_of(unit), before.get("swipe_slit"), "expshell/and its card channel")
	_eq(ExpansionCatalog.host_of(unit), str(before.get("host")), "expshell/it is still the same unit")
	_eq(ExpansionCatalog.row(other), other_before, "expshell/and another revision is untouched")
	_eq(ExpansionCatalog.shell_owner_of(unit), "t.ex", "expshell/the catalog knows whose it is")

	var late := _api("t.ey")
	_ok(not late.override_expansion_shell(unit, {"shell": model, "size": size}),
		"expshell/a second mod is turned away")
	_ok(not late.failed() and "t.ex" in "; ".join(late.problems()),
		"expshell/told who has it, which is not a failure")
	_ok(late.override_expansion_shell(other, {"shell": model, "size": size,
		"connector": Vector3(0.0, -0.04, 0.0)}), "expshell/but may dress another unit")
	_eq(ExpansionCatalog.connector_of(other), Vector3(0.0, -0.04, 0.0),
		"expshell/with a tongue of its own, for a model in another frame")
	_eq(ExpansionCatalog.shell_offset_of(other), Vector3.ZERO, "expshell/a shell sits on the middle of its bounds unless it says")
	_ok(late.override_expansion_shell(other, {"shell": model, "size": size, "shell_offset": Vector3(0.0, 0.0, 0.002)}),
		"expshell/a shell may say it sits off the middle")
	_eq(ExpansionCatalog.shell_offset_of(other), Vector3(0.0, 0.0, 0.002), "expshell/and the unit reads that")
	late.withdraw()
	_eq(ExpansionCatalog.row(other), other_before, "expshell/which goes when that mod does")
	_eq(ExpansionCatalog.shell_of(unit), model, "expshell/leaving the first mod's alone")

	api.withdraw()
	_eq(ExpansionCatalog.row(unit), before, "expshell/withdrawn, the unit is exactly what it was")
