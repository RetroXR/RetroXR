## Temporary: C64 games from the owner's RomM server, through the game's own path --
## the RomM downloader, the ScreenScraper queue, the spawn menu's spawn -- each
## checked to come out as its medium (cart, tape, 5.25 in disk) wearing its art.
##   godot --path . --resolution 1280x720 res://DevTools/romm/c64_romm_probe.tscn -- --out=<folder>
extends Node

const SID := "c64"
const PICKS := {
	"Attack of the Mutant Camels (USA).crt": "cart",
	"Jack Attack (USA, Europe).bin": "cart",
	"Attack of the Mutant Camels (Europe).tap": "tape",
	"Viking Raider (USA, Europe).d64": "floppy525",
	"4th & Inches (USA).nib": "floppy525",
}
const MENU_SCRIPT := "res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"

var _fails: Array[String] = []
var _out := ""
var _menu: Node3D = null
var _cam: Camera3D = null
var _done := {}
var _scraped := {}


func _ok(c: bool, m: String) -> void:
	print("[c64romm] %s  %s" % ["PASS" if c else "FAIL", m])
	if not c:
		_fails.append(m)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	get_tree().create_timer(900.0).timeout.connect(func() -> void:
		print("[c64romm] TIMEOUT")
		_finish())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	await _frames(5)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	Library.ensure()
	var cfg: RommConfig = Library.romm_config
	_ok(cfg != null and cfg.is_configured(), "RomM is set up (%s)" % (cfg.base_url if cfg != null else "none"))
	var rows: Array = RommCatalog.read_rows(SID)
	if rows.size() < 1000:
		# As opening the C64's card does: sync the platform (RomM's id 40) into the
		# system's ROM folder.
		print("[c64romm] %d rows in %s; syncing the platform" % [rows.size(), RomLibrary.rom_dir_for_system(SID)])
		var synced := [false]
		Library.romm_catalog.sync_finished.connect(func(_s: String, ok: bool, added: int, _r: int, err: String) -> void:
			print("[c64romm] sync finished ok=%s added=%d %s" % [ok, added, err])
			synced[0] = true)
		_ok(Library.romm_catalog.sync_platform(SID, 40, true), "the C64 platform sync starts")
		var ts := Time.get_ticks_msec()
		while not synced[0] and Time.get_ticks_msec() - ts < 300000:
			await get_tree().process_frame
		rows = RommCatalog.read_rows(SID)
	print("[c64romm] %d C64 rows in the RomM index" % rows.size())
	_ok(rows.size() > 1000, "the C64 RomM index is synced (%d rows)" % rows.size())
	var dl: RommDownloader = Library.romm_downloader
	dl.download_finished.connect(func(id: int, ok: bool, path: String, err: String) -> void:
		_done[id] = [ok, path, err])
	var sq: ScrapeQueue = Library.scrape_queue
	sq.completed.connect(func(p: String, _s: String, result: Dictionary, accepted: bool) -> void:
		_scraped[p] = ["ok", accepted, str(result.get("name", ""))])
	sq.failed.connect(func(p: String, _s: String, err: String) -> void:
		_scraped[p] = ["failed", false, err])
	_stage()
	var pieces: Array = []
	var x := -0.36
	for fs: String in PICKS:
		var row: Dictionary = {}
		for r: Dictionary in rows:
			if str(r.get("fs_name", "")) == fs:
				row = r
				break
		_ok(not row.is_empty(), "%s is in the RomM index" % fs)
		if row.is_empty():
			continue
		var id := int(row.get("id", 0))
		# 1. Download through the game's RomM downloader (or the copy it already has).
		var path: String = Library.romm_cache.cached_path_for_rom(SID, id) if Library.romm_cache.has_method("cached_path_for_rom") else ""
		if path.is_empty() or not FileAccess.file_exists(path):
			dl.enqueue(row, SID)
			var t0 := Time.get_ticks_msec()
			while not _done.has(id) and Time.get_ticks_msec() - t0 < 120000:
				await get_tree().process_frame
			var res: Array = _done.get(id, [false, "", "timed out"])
			_ok(bool(res[0]), "%s downloads from RomM (%s)" % [fs, res[2] if not res[0] else res[1]])
			path = str(res[1])
		else:
			print("[c64romm] %s already downloaded at %s" % [fs, path])
		if path.is_empty() or not FileAccess.file_exists(path):
			continue
		# 2. Scrape it through the game's ScreenScraper queue.
		if ScrapeQueue.needs_scrape(Library.gamelists, SID, path):
			sq.enqueue(path, SID, {})
			var t1 := Time.get_ticks_msec()
			while not _scraped.has(path) and Time.get_ticks_msec() - t1 < 180000:
				await get_tree().process_frame
			var s: Array = _scraped.get(path, ["timed out", false, ""])
			_ok(s[0] == "ok", "%s scrapes (%s %s)" % [fs, s[0], s[2]])
		else:
			print("[c64romm] %s was scraped before" % fs)
		var have_label := _any_file(MediaDimensions.media_image_paths(SID, path, "label"))
		var have_box := _any_file(MediaDimensions.media_image_paths(SID, path, "box"))
		print("[c64romm] %s art: label %s, box %s" % [fs, have_label, have_box])
		# 3. Spawn it as the menu does.
		var known := {}
		for n in get_tree().get_nodes_in_group("spawned"):
			known[n] = true
		await _menu.call("_on_spawn_cartridge_requested", path, str(row.get("name", fs)), SID, {})
		var cart: RetroCartridge = null
		for w in 300:
			for n in get_tree().get_nodes_in_group("spawned"):
				if not known.has(n) and n is RetroCartridge:
					cart = n
			if cart != null:
				break
			await get_tree().process_frame
		_ok(cart != null, "%s spawns a game piece" % fs)
		if cart == null:
			continue
		_ok(cart.kind() == PICKS[fs], "%s spawns as a %s (got %s)" % [fs, PICKS[fs], cart.kind()])
		await _frames(60)
		var loader := cart.get_node_or_null("LabelLoader")
		for w in 300:
			if loader == null or not is_instance_valid(loader) or not loader.call("is_busy"):
				break
			await get_tree().process_frame
		await _frames(10)
		var art := _art_on(cart)
		print("[c64romm] %s piece art: %s" % [fs, art])
		if have_label:
			_ok(not art.is_empty(), "%s wears its scraped label" % fs)
		pieces.append(cart)
		if cart is RigidBody3D:
			(cart as RigidBody3D).freeze = true
		cart.global_basis = Basis.IDENTITY
		cart.global_position = Vector3(x, 0.08, 0.0)
		x += 0.18
	await _frames(30)
	if not _out.is_empty():
		DirAccess.make_dir_recursive_absolute(_out)
		for side: String in ["front", "back"]:
			var z := 1.0 if side == "front" else -1.0
			_cam.position = Vector3(0.0, 0.16, z)
			_cam.look_at(Vector3(0.0, 0.08, 0.0))
			await _frames(20)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(_out.path_join("c64_romm_%s.png" % side))
		# Each piece close, from the front and from above.
		var i := 0
		for piece: Node3D in pieces:
			var c := piece.global_position
			for view: String in ["front", "top"]:
				_cam.position = c + (Vector3(0.0, 0.02, 0.26) if view == "front" else Vector3(0.0, 0.26, 0.02))
				_cam.look_at(c)
				await _frames(10)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(_out.path_join("piece%d_%s.png" % [i, view]))
			i += 1
	_finish()


func _any_file(paths: PackedStringArray) -> bool:
	for p in paths:
		if FileAccess.file_exists(p):
			return true
	return false


## What carries the piece's scraped art, or "".
func _art_on(cart: RetroCartridge) -> String:
	var shell := cart.get_node_or_null("TapeShell")
	if shell != null:
		for n in shell.find_children("LabelA*", "MeshInstance3D", true, false):
			var mat := (n as MeshInstance3D).get_active_material(0) as StandardMaterial3D
			if mat != null and mat.albedo_texture != null:
				return "tape LabelA %s" % mat.albedo_texture.get_size()
	var lay := cart.find_child("ModelLabelArt", true, false) as MeshInstance3D
	if lay != null:
		var m := lay.material_override as StandardMaterial3D
		if m == null:
			m = lay.get_surface_override_material(0) as StandardMaterial3D
		if m != null and m.albedo_texture != null:
			return "ModelLabelArt %s" % m.albedo_texture.get_size()
	var lm := cart.get_node_or_null("LabelMesh") as MeshInstance3D
	if lm != null and lm.visible:
		var m2 := lm.get_surface_override_material(0) as StandardMaterial3D
		if m2 != null and m2.albedo_texture != null:
			return "LabelMesh %s" % m2.albedo_texture.get_size()
	for n in cart.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if "abel" in mi.name and mi.is_visible_in_tree():
			var m3 := mi.get_active_material(0) as StandardMaterial3D
			if m3 != null and m3.albedo_texture != null and m3.albedo_texture.get_size().x > 64:
				return "%s %s" % [mi.name, m3.albedo_texture.get_size()]
	return ""


func _stage() -> void:
	_menu = Node3D.new()
	add_child(_menu)
	_menu.set_script(load(MENU_SCRIPT))
	_menu.set_process(false)
	_menu.set_physics_process(false)
	_menu.set_process_input(false)
	_menu.set_process_unhandled_input(false)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(8, 0.2, 8)
	shape.position = Vector3(0, -0.1, 0)
	floor_body.add_child(shape)
	add_child(floor_body)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20, 20)
	floor_mesh.mesh = plane
	add_child(floor_mesh)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.47, 0.5)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.9, 0.92)
	env.environment.ambient_light_energy = 0.7
	add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-55, 25, 0)
	add_child(key)
	_cam = Camera3D.new()
	_cam.fov = 45.0
	add_child(_cam)
	_cam.make_current()


func _finish() -> void:
	print("[c64romm] %s (%d failed)" % ["ALL CHECKS PASSED" if _fails.is_empty() else "FAILURES", _fails.size()])
	for f in _fails:
		print("[c64romm]   failed: %s" % f)
	get_tree().quit(0 if _fails.is_empty() else 1)
