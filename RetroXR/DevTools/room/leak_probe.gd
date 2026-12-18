## What is still alive outside the tree when the app quits: spawns consoles and sets
## through the spawn menu's own code (or loads a whole room, which restores its saved
## slot), lets them settle, prints the orphan nodes, then quits. Run with --verbose so
## Godot lists every object leaked past teardown too. A visual node leaked past the tree
## is what aborted release builds on quit before engine patch dependency-release-unhook
## (engine-patches.md); `Pages in use ... GeometryInstance` at exit says one is there.
##
##   "$godot" --verbose --path RetroXR --resolution 320x240 --position 20,20 \
##       res://DevTools/room/leak_probe.tscn -- --no-mods [--count=N] [--tvs=N]
##   ... leak_probe.tscn -- --room=res://Scenes/ChicagoHighRiseScene.tscn
##
## Run it windowed on a real GPU: under WSL's lavapipe a full room stalls in present.
## Measured on Windows 2026-12-17: 44 spawned and the 236-object Chicago room both
## leave no orphan and no visual node, only ~60 unreferenced RefCounteds.
extends Node3D

const MENU_SCRIPT := "res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"
const SYSTEMS := ["nes", "snes", "n64", "genesis", "psx", "ps2", "gc", "wii", "dreamcast",
	"saturn", "gb", "gba", "nds", "atari2600", "c64", "mastersystem", "famicom", "3do",
	"xbox", "pcengine", "neogeo", "virtualboy", "gamegear", "lynx"]

var _menu: Node3D = null


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ensure_menu() -> void:
	if _menu != null:
		return
	_menu = Node3D.new()
	_menu.name = "SpawnMenuStandIn"
	add_child(_menu)
	_menu.set_script(load(MENU_SCRIPT))
	_menu.set_process(false)
	_menu.set_physics_process(false)
	_menu.set_process_input(false)
	_menu.set_process_unhandled_input(false)


func _token(systemid: String) -> String:
	for item: Dictionary in SpawnCatalog.items_for(systemid):
		if str(item.get("kind", "")) == "system":
			return SpawnCatalog.spawn_token(systemid, item)
	return ""


func _ready() -> void:
	var count := SYSTEMS.size()
	var tvs := 4
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--count="):
			count = int(a.substr(8))
		elif a.begins_with("--tvs="):
			tvs = int(a.substr(6))
	get_tree().create_timer(3000.0).timeout.connect(func() -> void:
		print("[leak] TIMEOUT")
		get_tree().quit(2))
	await _frames(5)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 1.6, 2.5)
	cam.look_at(Vector3(0, 0.8, 0))
	cam.current = true
	var room := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--room="):
			room = a.substr(7)
	if not room.is_empty():
		# The room restores its own slot (the prefs' slot for its id), as on a boot.
		add_child((load(room) as PackedScene).instantiate())
		var last := -1
		var still := 0
		while still < 20:
			await get_tree().create_timer(1.0).timeout
			var n := get_tree().get_nodes_in_group("spawned").size()
			still = still + 1 if n == last and n > 0 else 0
			last = n
		print("[leak] room settled with %d spawned" % last)
		count = 0
		tvs = 0
	_ensure_menu()
	for i in mini(count, SYSTEMS.size()):
		var tok := _token(SYSTEMS[i])
		if tok.is_empty():
			print("[leak] no system token for %s" % SYSTEMS[i])
			continue
		await _menu.call("_on_spawn_requested", tok)
		await _frames(2)
	for i in tvs:
		await _menu.call("_on_spawn_requested", "tv:retroxr_crt")
		await _frames(2)
	await get_tree().create_timer(3.0).timeout
	print("[leak] spawned=%d nodes=%d orphans=%d" % [get_tree().get_nodes_in_group("spawned").size(),
		get_tree().get_node_count(), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
	print("[leak] ORPHANS BEFORE QUIT BEGIN")
	Node.print_orphan_nodes()
	print("[leak] ORPHANS BEFORE QUIT END")
	get_tree().quit(0)
