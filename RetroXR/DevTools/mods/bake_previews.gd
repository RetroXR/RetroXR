## bake_previews — build the menu's things once with a chosen set of mods, and
## write each one's copy and picture, and what it draws in a word, for a pack to ship.
##
## One RUN of the preview bake; Tools/bake_mod_previews.py (which says how the runs
## add up to a pack's menu_copies/) starts it, WINDOWED (headless draws no picture):
##
##   "$godot" --path RetroXR --resolution 320x240 --position 20,20 \
##       res://DevTools/mods/bake_previews.tscn -- --bake-mods=<folder of packs> \
##       --owner=<mod id the files are written for> --tokens=<json list | walk> --report=<json>
##
## `--bake-mods` is ModManager's: exactly those packs run, all on. `--tokens=walk`
## takes every token the menu's pages stand for (SpawnView.collect_page_tokens);
## with `--list-only` they are only reported, with the mods that match each.
## Files go to res://mods/<owner>/menu_copies/ (gitignored, never exported): the
## paths the copies refer to each other by are the ones they will have in the pack.
##
## `--groups=<json>` (with `--owner` and `--tokens` still given): several owners' things in
## ONE run, [{"owner", "tag", "tokens"}, ...], each group built and written in turn beside its
## own mod. A run is 40 s of the game starting and under a second a thing, so the bake puts
## every mod whose things no other running mod can change into one (Family.merged). A copy
## that came to refer into another owner's folder is named in its row ("stray") and refused.
##
## `--repair` (with `--tokens=<json list>`): only the parts those things draw that
## were shipped EMPTY are written again (MenuCopyShipper.repair_only), under the
## names they have, into res://mods/<owner>/menu_copies/parts/; no copy, picture or
## report row. For putting a baked pack right without baking its family again.
##
## `--verify` (with `--bake-mods=<baked packs> --tokens=walk`) builds and writes
## nothing: for every thing the menu stands for it loads what a tile would take (a
## pack's copy and picture, or the game's), and names each that would be BUILT.
extends Node

const MENU := preload("res://Scenes/UI/spawn_menu.tscn")

var _owner := ""
var _groups: Array = []
var _tokens_arg := ""
var _report := ""
var _list_only := false
## `--mine=<mod id>` (with --tokens=walk): of everything the menu stands for, only the things
## that mod matches or adds are built and reported; `listed` in the report says how many the
## walk found. One launch for one mod's bake (bake_mod_previews.py --one).
var _mine := ""
var _verify := false
var _controller: Node3D = null


## Sixty frames a second by the clock, with --disable-vsync. With vsync and the monitor asleep Windows
## hands out about four a second (13 s a thing instead of half of one, 2026-12-19); with neither, a thing
## had settled before its late textures were read, and the waits below, in game time, were over at once.
var _paced := 0


func _process(_delta: float) -> void:
	if DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED:
		return
	var left := 16667 - (Time.get_ticks_usec() - _paced)
	if left > 0:
		OS.delay_usec(left)
	_paced = Time.get_ticks_usec()


## The running mods' machines of a platform the Systems page has no card for on this desk (a platform is
## listed by what is known of its cores, and a scratch user:// may know nothing): the walk passes none of
## them, and a headset would have to build each to show it. Each in every color it comes in, and the colors
## mods offer for a peripheral that is on no page either (a DualShock 4's).
static func _models_off_the_page(walked: Array, running: PackedStringArray) -> Array:
	var out: Array = []
	for entry: String in running:
		for row: Variant in SystemModelRegistry.rows_of_mod(entry.get_slice("@", 0)):
			var id := str((row as Dictionary).get("id", "")) if row is Dictionary else str(row)
			var platform := SystemModelRegistry.platform_of(id)
			var head := "model:%s:" % platform
			if platform.is_empty() or walked.any(func(t: Variant) -> bool: return str(t).begins_with(head)):
				continue
			out.append(head + id)
			# The first entry is the machine as it comes.
			for v: Dictionary in SystemModelRegistry.variants_of(id).slice(1):
				out.append("%s%s:%s:%s" % [SpawnCatalog.MODEL_AS, str(v["id"]), platform, id])
	for key: String in SpawnCatalog._offered_variants:
		var spawn := key.get_slice("|", key.get_slice_count("|") - 1)
		if walked.any(func(t: Variant) -> bool: return str(t) == spawn or str(t).ends_with(":" + spawn)):
			continue
		if not out.has(spawn):
			out.append(spawn)
		for v: Dictionary in SpawnCatalog.offered_variants(key).slice(1):
			var token := "%s%s:%s" % [SpawnCatalog.AS, str(v["id"]), spawn]
			if not out.has(token):
				out.append(token)
	if not out.is_empty():
		print("[bake] not on the page, added: %s" % [", ".join(PackedStringArray(out))])
	return out


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--owner="):
			_owner = a.trim_prefix("--owner=")
		elif a.begins_with("--tokens="):
			_tokens_arg = a.trim_prefix("--tokens=")
		elif a.begins_with("--report="):
			_report = a.trim_prefix("--report=")
		elif a.begins_with("--groups="):
			var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(a.trim_prefix("--groups=")))
			_groups = read if read is Array else []
			if _groups.is_empty():
				print("[bake] --groups names no group: %s" % a)
				get_tree().quit(1)
				return
		elif a.begins_with("--tag="):
			MenuThumbBaker.ship_tag = a.trim_prefix("--tag=")
		elif a == "--verify":
			_verify = true
			_list_only = true
			_owner = "_bake_verify"
			_report = "user://bake_verify.json"
		elif a == "--list-only":
			_list_only = true
		elif a.begins_with("--mine="):
			_mine = a.trim_prefix("--mine=")
		elif a == "--repair":
			MenuThumbBaker.repairing = true
	if _owner.is_empty() or _tokens_arg.is_empty() or _report.is_empty():
		print("[bake] needs --owner, --tokens and --report")
		get_tree().quit(1)
		return
	get_tree().create_timer(3000.0).timeout.connect(func() -> void:
		print("[bake] TIMEOUT")
		get_tree().quit(1))
	# The region the game's own copies are shipped for: one region, one answer.
	MenuThumbBaker._read_manifest()
	AppPrefs.mains_region = MenuThumbBaker._manifest_region
	AppPrefs.menu_live_3d = true
	MenuThumbBaker.shipping = true
	MenuThumbBaker.ship_dir = ModPreviews.dir_of(_owner)
	var sub := SubViewport.new()
	sub.size = Vector2i(2200, 1800)
	sub.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(sub)
	var menu := MENU.instantiate() as Control
	sub.add_child(menu)
	for i in 90:
		await get_tree().process_frame
	_controller = Node3D.new()
	_controller.set_script(load("res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"))
	var view: Variant = menu.call("spawn_view")
	view.set_token_builder(_controller.build_for_picture)
	view._bake_shipped = true
	var baker: MenuThumbBaker = view._thumbs
	var running: PackedStringArray = Mods.fingerprint()
	print("[bake] %d mods running: %s" % [running.size(), ", ".join(running.slice(0, 8))])

	var tokens: Array = []
	if _tokens_arg == "walk":
		tokens = await view.collect_page_tokens()
		tokens.append_array(_models_off_the_page(tokens, running))
	else:
		var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(_tokens_arg))
		tokens = read if read is Array else []
	tokens.sort()
	print("[bake] %d things" % tokens.size())
	MenuThumbBaker._refresh_touch()
	var listed := tokens.size()
	var walked: Array = tokens.duplicate() if not _mine.is_empty() else []
	if not _mine.is_empty():
		# And what the game ships a copy of that no page here stands for: a pad or a mouse of a platform
		# with no card on this desk, which a mod may dress without adding a machine.
		for token: String in MenuThumbBaker.manifest_tokens():
			if not tokens.has(token):
				tokens.append(token)
		# The walk made every tile it passed ask for its thing: some four hundred builds this
		# mod's few would wait behind (and be given up on, 90 s with nothing moving).
		baker.drop_builds()
		tokens = tokens.filter(func(t: Variant) -> bool:
			return str(t).split(":").has(_mine) or MenuThumbBaker.matching_mods(str(t), {}).has(_mine))
		print("[bake] %d of them %s matches or adds" % [tokens.size(), _mine])
	if _verify:
		MenuThumbBaker.shipping = false
		_check(tokens)
		return
	var things := {}
	var failed := PackedStringArray()
	# One owner's things at a time: each is written beside ITS mod, under its own tag.
	var groups: Array = _groups
	if groups.is_empty():
		groups = [{"owner": _owner, "tag": MenuThumbBaker.ship_tag, "tokens": tokens}]
	for group: Dictionary in groups:
		MenuThumbBaker.ship_dir = ModPreviews.dir_of(str(group["owner"]))
		MenuThumbBaker.ship_tag = str(group.get("tag", ""))
		var theirs: Array = group["tokens"]
		if groups.size() > 1:
			print("[bake] group %s%s: %d things" % [group["owner"], MenuThumbBaker.ship_tag, theirs.size()])
		if not _list_only:
			await _build(baker, theirs)
		for token: String in theirs:
			var row: Dictionary = baker.shipped_rows.get(token, {})
			if row.is_empty() and not _list_only:
				failed.append(token)
				continue
			var out := row.duplicate()
			out["matching"] = MenuThumbBaker.matching_mods(token, row).keys()
			if not _list_only:
				out["picture"] = _write_picture(baker, token)
				var parts := {}
				var stray := {}
				_parts_of(MenuThumbBaker.ship_dir.path_join(str(row["file"])), parts, stray)
				out["parts"] = parts.keys()
				if not stray.is_empty():
					out["stray"] = stray.keys()
					print("[bake] %s refers outside its owner's folder: %s" % [token, ", ".join(PackedStringArray(stray.keys()))])
			things[token] = out
	print("[bake] %d built, %d not: %s" % [things.size(), failed.size(), ", ".join(failed)])
	var wrote := JsonStore.write_text(_report, JSON.stringify({"running": running, "things": things, "listed": listed, "walked": walked,
		"failed": failed, "region": AppPrefs.mains_region, "format": ModPreviews.FORMAT,
		"twin": MenuThumbBaker.TWIN_VERSION, "picture": MenuThumbBaker.VERSION}), "bake")
	print("[bake] %s" % ("DONE" if wrote else "could not write the report"))
	get_tree().quit(0 if wrote else 1)


func _check(tokens: Array) -> void:
	var by_mod := 0
	var by_game := 0
	var built := PackedStringArray()
	var broken := PackedStringArray()
	for token: String in tokens:
		var mod_copy := MenuThumbBaker.mod_copy_of(token)
		var file := str(mod_copy.get("file", ""))
		if file.is_empty() and MenuThumbBaker.has_shipped_copy(token):
			file = MenuThumbBaker.shipped_copy_path(token)
			by_game += 1
		elif not file.is_empty():
			by_mod += 1
		else:
			built.append("%s (%s)" % [token, ", ".join(MenuThumbBaker.mods_touching(token))])
			continue
		var packed := ResourceLoader.load(file, "PackedScene") as PackedScene
		var made := packed.instantiate() if packed != null else null
		var drawn := made.find_children("*", "GeometryInstance3D", true, false).size() if made != null else 0
		var empty := 0
		if made != null:
			for mi: Node in made.find_children("*", "MeshInstance3D", true, false):
				empty += 1 if (mi as MeshInstance3D).mesh == null else 0
			made.free()
		var picture := str(mod_copy.get("picture", ""))
		var img := Image.new()
		if drawn == 0 or empty > 0:
			broken.append("%s: %s draws %d parts, %d with no mesh" % [token, file, drawn, empty])
		elif not picture.is_empty() and img.load_webp_from_buffer(FileAccess.get_file_as_bytes(picture)) != OK:
			broken.append("%s: picture %s" % [token, picture])
	print("[bake] VERIFY %d things: %d from a pack, %d from the game, %d would be BUILT, %d broken" % [tokens.size(),
		by_mod, by_game, built.size(), broken.size()])
	for line: String in built:
		print("[bake] would build: " + line)
	for line: String in broken:
		print("[bake] BROKEN: " + line)
	get_tree().quit(0 if broken.is_empty() else 1)


func _build(baker: MenuThumbBaker, tokens: Array) -> void:
	var waiting := {}
	for token: String in tokens:
		if baker.get_or_request_token(token, true) == null:
			waiting[token] = true
	var last_left := -1
	var still := 0
	while not waiting.is_empty() and still < 90:
		await get_tree().create_timer(1.0).timeout
		for token: String in waiting.keys():
			if baker.get_or_request_token(token, true) != null or baker._failed.has(baker._token_key(token)):
				waiting.erase(token)
		still = still + 1 if waiting.size() == last_left else 0
		if waiting.size() != last_left:
			last_left = waiting.size()
			print("[bake] %d of %d left" % [waiting.size(), tokens.size()])
	if not waiting.is_empty():
		print("[bake] nothing moved for 90 s: gave up on %s" % ", ".join(PackedStringArray(waiting.keys())))


## The parts this bake wrote that `file` draws with, a mesh's textures too. `stray` takes
## every baked part it refers to that is NOT its owner's or the game's: another mod's folder.
func _parts_of(file: String, into: Dictionary, stray: Dictionary) -> void:
	var own := MenuThumbBaker.ship_dir.path_join("parts") + "/"
	for dep: String in ResourceLoader.get_dependencies(file):
		for piece: String in dep.split("::", false):
			if piece.begins_with(own):
				if not into.has(piece.get_file()):
					into[piece.get_file()] = true
					_parts_of(piece, into, stray)
			elif piece.contains("/menu_copies/") and not piece.begins_with("res://Textures/menu_copies/"):
				stray[piece] = true


## The thing's flat picture as WebP bytes under a name the editor's import leaves alone.
func _write_picture(baker: MenuThumbBaker, token: String) -> String:
	var tex := baker.get_or_request_token(token, true)
	if tex == null:
		return ""
	var name := MenuThumbBaker.shipped_name(token).get_basename() + MenuThumbBaker.ship_tag + ".pic"
	var file := FileAccess.open(MenuThumbBaker.ship_dir.path_join(name), FileAccess.WRITE)
	if file == null:
		print("[bake] could not write %s (%s)" % [name, error_string(FileAccess.get_open_error())])
		return ""
	file.store_buffer(tex.get_image().save_webp_to_buffer(true, 0.9))
	file.close()
	return name
