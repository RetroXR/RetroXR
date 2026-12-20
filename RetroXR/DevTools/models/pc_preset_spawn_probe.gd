## Every PC a PC card offers (its models and its prebuilt rows), spawned through the spawn menu's own code, and what is
## seated in it once it is in the room. Headless:
##
##   "$godot" --headless --path RetroXR res://DevTools/models/pc_preset_spawn_probe.tscn -- --no-mods
##
## Prints [pcspawn] PASS/FAIL lines and exits 1 on a failure.
extends Node3D

const MENU_SCRIPT := "res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"
const CARDS := ["dos", "win3x", "win9x", "win"]

var _failures: Array[String] = []
var _menu: Node3D = null


func _ok(cond: bool, msg: String) -> void:
	print("[pcspawn] %s  %s" % ["PASS" if cond else "FAIL", msg])
	if not cond:
		_failures.append(msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	var cam := Camera3D.new()
	add_child(cam)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 0.2, 40)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.1, 0)
	add_child(floor_body)
	_menu = Node3D.new()
	_menu.name = "SpawnMenuStandIn"
	add_child(_menu)
	_menu.set_script(load(MENU_SCRIPT))
	_menu.set_process(false)
	_menu.set_physics_process(false)
	_menu.set_process_input(false)
	_menu.set_process_unhandled_input(false)
	await _frames(5)
	for card: String in CARDS:
		for item: Dictionary in SpawnCatalog.items_for(card):
			var token := SpawnCatalog.spawn_token(card, item)
			var label := str(item.get("label", ""))
			var is_model := str(item.get("kind", "")) == "model" or token.begins_with("model:") or item.has("model_id")
			if not (token.begins_with(PcPresets.PREFIX) or (is_model and str(item.get("model_id", "")) == "pc_modular")):
				continue
			await _check(card, label, token)
			await _check_picture(card, label, token)
	print("[pcspawn] RESULT %d failed" % _failures.size())
	get_tree().quit(1 if not _failures.is_empty() else 0)


## The menu's 3D tile: the thing built for its picture in a stage that is not the room, then what MenuThumbBaker keeps
## of it (free_companions). Its parts must go with it, and nothing may stay behind in the stage.
func _check_picture(card: String, label: String, token: String) -> void:
	var stage := Node3D.new()
	stage.name = "Stage"
	add_child(stage)
	var thing: Node3D = await _menu.call("build_for_picture", token)
	if thing == null:
		_ok(false, "%s / %s: no picture thing" % [card, label])
		stage.queue_free()
		return
	stage.add_child(thing)
	await _frames(30)
	MenuThumbBaker.free_companions(thing)
	var with_it := thing.find_children("*", "PcPart", true, false).size()
	var left := 0
	for n in stage.get_children():
		if n is PcPart:
			left += 1
	# The empty case: the card's tower row ("Empty PC Tower"), or an old room's bare preset.
	var bare := token.contains("pc_preset:bare") or token.ends_with(":pc_modular")
	print("[pcspawn] picture %s / %s: %d parts with it, %d left in the stage" % [card, label, with_it, left])
	_ok(left == 0 and (with_it == 0) == bare, "picture %s / %s carries its parts" % [card, label])
	# MenuThumbBaker._hand_over: out of the stage, into the tile that takes it. Every socket must still hold its part.
	var tile := Node3D.new()
	tile.name = "Tile"
	add_child(tile)
	var seats := MenuThumbBaker.keep_seats(thing)
	stage.remove_child(thing)
	MenuThumbBaker.give_back_seats(seats)
	tile.add_child(thing)
	await _frames(10)
	var seated := _seated(thing)
	print("[pcspawn] handed %s / %s: %d seated in the tile" % [card, label, seated])
	_ok((seated == 0) == bare, "picture %s / %s keeps its parts seated when handed to its tile" % [card, label])
	tile.queue_free()
	stage.queue_free()
	await _frames(3)


## Every part held by a socket anywhere in `thing` (the case's seats and the board's own).
func _seated(thing: Node) -> int:
	var n := 0
	for zone: Node in thing.find_children("*", "XRToolsSnapZone", true, false):
		var held: Variant = zone.get("picked_up_object")
		if typeof(held) == TYPE_OBJECT and is_instance_valid(held) and held is PcPart:
			n += 1
	return n


func _check(card: String, label: String, token: String) -> void:
	var known := {}
	for n in get_tree().get_nodes_in_group("spawned"):
		known[n] = true
	await _menu.call("_on_spawn_requested", token)
	var sys: RetroSystem = null
	for i in 120:
		for n in get_tree().get_nodes_in_group("spawned"):
			if not known.has(n) and n is RetroSystem:
				sys = n
		if sys != null:
			break
		await get_tree().process_frame
	if sys == null:
		_ok(false, "%s / %s (%s): nothing spawned" % [card, label, token])
		return
	sys.freeze = true
	await _frames(40)
	var m := sys.get_model() as RetroSystemModelPCModular
	if m == null:
		_ok(false, "%s / %s: model is %s, not the modular tower" % [card, label, sys.model_id])
		sys.queue_free()
		return
	var seated := 0
	for n: String in m.seat_names():
		if m.seat(n).has_snapped_object():
			seated += 1
	var preset := str(sys.get_meta(RetroSystemModelPCModular.PRESET_META, ""))
	var want_bare := token.contains("pc_preset:bare") or token.ends_with(":pc_modular")
	_ok((preset == "bare") == want_bare, "%s / %s spawns as the row says (preset %s)" % [card, label, preset])
	print("[pcspawn] %s / %s  token=%s systemid=%s preset=%s seated=%d gap='%s'" % [card, label, token, sys.systemid, preset,
		seated, m.power_gap()])
	if want_bare:
		_ok(seated == 0, "%s / %s is the empty case" % [card, label])
	else:
		_ok(seated > 0 and m.power_gap() == "", "%s / %s comes whole" % [card, label])
	sys.queue_free()
	for n in get_children():
		if n is PcPart:
			n.queue_free()
	await _frames(5)
