## The Nintendo DS beyond the DS itself: the DSi and DSi XL stand-ins, the two Paks for SLOT-2, the headset and the loose
## stylus. Needs no ROM, core or system file.
##
##   godot --headless --path RetroXR res://Tests/ds_family_tests.tscn [-- --only=paks]
##
## Groups:
##   dsi/      both stand-ins build from the nds card, with no SLOT-2; the console mode is pinned only when every DSi file
##             is there, and a power-on without them says it runs as a DS; the volume keys step the volume
##   paks/     SLOT-2 takes a Pak and the card slot does not; each pins its own core option, and only while it is in
##   restore/  the option file is as it was after power-off, whether it had the key or not
##   rumble/   the seated Pak shakes and the hand feels it; pulled mid-run, neither
##   headset/  one ear, a microphone at its end that the DS in whose jack it is hears from, worn on the left; saved
##   stylus/   a stylus of its own, saved as one, its tip at its nib
extends "res://Tests/test_suite.gd"

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const HEADSET := preload("res://Scenes/Objects/appliances/ds_headset.tscn")
const STYLUS := preload("res://Scenes/Objects/peripherals/ds_stylus.tscn")
const PAKS := {"nds_rumble_pak": "rumble-pak", "nds_memory_expansion_pak": "expansion-pak"}
const SLOT2_KEY := "melonds_slot2_device"
const MODE_KEY := "melonds_console_mode"

var _only := ""
var _spawned: Array[Node] = []


## Stands in for a controller on port 1: records what the motor is told.
class PadStub extends Node3D:
	var weak := -1.0
	var strong := -1.0
	func set_rumble(w: float, s: float) -> void:
		weak = w
		strong = s


func _ready() -> void:
	suite_tag = "ds_family"
	get_tree().create_timer(150.0).timeout.connect(func() -> void:
		print("[ds_family] TIMEOUT")
		get_tree().quit(1))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only = arg.split("=")[1]
	for c: Array in [["dsi", _t_dsi], ["paks", _t_paks], ["restore", _t_restore], ["rumble", _t_rumble],
			["headset", _t_headset], ["stylus", _t_stylus]]:
		if not _only.is_empty() and _only != str(c[0]):
			continue
		await (c[1] as Callable).call()
		await _clear()
	_finish()


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame


func _clear() -> void:
	for n in _spawned:
		if is_instance_valid(n):
			if n.has_method("drop_and_free"):
				n.call("drop_and_free")
			else:
				n.queue_free()
	_spawned.clear()
	await _wait(5)


func _place(node: Node3D) -> void:
	node.position = Vector3(_spawned.size() * 2.0, 1, 0)
	if node is RigidBody3D:
		(node as RigidBody3D).freeze = true
	add_child(node)
	node.add_to_group("spawned")
	_spawned.append(node)


func _ds(model_id: String) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "nds"
	sys.model_id = model_id
	_place(sys)
	await _wait(20)
	return sys


func _pak(id: String) -> RetroExpansion:
	var unit := EXPANSION_SCENE.instantiate() as RetroExpansion
	unit.expansion_id = id
	_place(unit)
	await _wait(10)
	return unit


# ── dsi/ ──────────────────────────────────────────────────────────────────────

func _t_dsi() -> void:
	var made: Array[String] = []
	var had := RetroSystemModelDSi.missing_files()
	for id: String in ["dsi_primitive", "dsi_xl_primitive"]:
		var sys := await _ds(id)
		var model := sys.get_model() as RetroSystemModelDSi
		_ok(model != null, "dsi/%s builds" % id)
		if model == null:
			continue
		_ok(sys.get_node_or_null("Slot2") == null, "dsi/%s has no SLOT-2" % id)
		_ok(model.power_cap() != null and model.find_child("StylusBay", true, false) != null,
			"dsi/%s has its POWER key and a stylus bay" % id)
		var key := model.power_cap()
		var power := sys.get_node("PowerButton") as VRButton
		var top := sys.to_local(key.global_transform * (key.get_aabb().get_center() + Vector3(0, key.get_aabb().size.y * 0.5, 0)))
		_ok(sys.to_local(power.global_position).distance_to(top) < 0.0005, "dsi/%s: the console's power button is on that key" % id)
		var rest := key.position
		power.set_latched_pressed(true)
		await _wait(30)
		var moved := key.position - rest
		_ok(moved.length() > 0.0004 and moved.length() < 0.0008 and moved.normalized().y < -0.95,
			"dsi/%s: pressed, the key goes straight down" % id, str(moved))
		power.set_latched_pressed(false)
		var before := model.get_volume()
		(model.get_node("VolumeDown") as VRButton).button_pressed.emit()
		_ok(is_equal_approx(model.get_volume(), before - RetroSystemModelDSi.VOLUME_STEP), "dsi/%s: volume down steps it" % id)
		(model.get_node("VolumeUp") as VRButton).button_pressed.emit()
		(model.get_node("VolumeUp") as VRButton).button_pressed.emit()
		_ok(is_equal_approx(model.get_volume(), 1.0), "dsi/%s: volume up steps it, no further than full" % id)
		if not had.is_empty():
			_ok(not model.get_forced_core_options().has(MODE_KEY), "dsi/%s: a file short, the console mode is left alone" % id)
			sys.expansion_launch().apply_expansion_launch()
			_ok(str(sys.expansion_launch().launch_notices).contains(had[0]), "dsi/%s: and the power-on names it" % id)
	var ds := await _ds("nds_primitive")
	ds.expansion_launch().apply_expansion_launch()
	_ok(ds.get_node_or_null("Slot2") != null and not str(ds.expansion_launch().launch_notices).contains("DSi mode"),
		"dsi/a DS has its SLOT-2, and no such notice")
	# The files that are missing, for as long as it takes to ask. None that is there is touched.
	for file: String in had:
		var path := FirmwareRequirements.destination(RetroSystemModelDSi.CORE, file)
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f != null:
			f.store_8(0)
			f.close()
			made.append(path)
	var bare := RetroSystemModelDSi.new()
	_eq(str(bare.get_forced_core_options().get(MODE_KEY, "")), "dsi", "dsi/with every file there it is pinned to DSi mode")
	bare.free()
	for path: String in made:
		DirAccess.remove_absolute(path)
	_eq(RetroSystemModelDSi.missing_files(), had, "dsi/the system folder is as it was")


# ── paks/ ─────────────────────────────────────────────────────────────────────

func _t_paks() -> void:
	var ds := await _ds("nds_primitive")
	var slot := ds.get_node("Slot2") as XRToolsSnapZone
	_ok(not ds.all_forced_options("melondsds").has(SLOT2_KEY), "paks/an empty SLOT-2 is the player's own option")
	for id: String in PAKS:
		var pak := await _pak(id)
		_ok(ds._accepts_slot2_media(pak), "paks/SLOT-2 takes %s" % id)
		_ok(not ds.accepts_media(pak), "paks/the card slot does not take %s" % id)
		slot.pick_up_object(pak)
		await _wait(5)
		_ok(ds.get_slot2_unit() == pak, "paks/%s is seated" % id)
		_eq(str(ds.all_forced_options("melondsds").get(SLOT2_KEY, "")), PAKS[id], "paks/%s is what the core is told" % id)
		_ok(not ds.all_forced_options("desmume").has(SLOT2_KEY), "paks/%s: and no other core" % id)
		_ok(not ds._system_name_label.text.contains("PAK"), "paks/%s: the nameplate is still the DS's" % id, ds._system_name_label.text)
		_eq(str(ds.expansion_boot().get("core", "")), "melondsds", "paks/%s runs on melonDS DS" % id)
		# Its contacts are in the slot and its grip at the front edge, as a Game Boy Advance cartridge's top is.
		var out := slot.global_basis.y.normalized()
		var inner := (pak.global_position - slot.global_position).dot(out) - 0.0345 * 0.5
		_ok(absf(inner + 0.035 * 0.5) < 0.0006, "paks/%s goes in as far as a cartridge does" % id, "%.5f" % inner)
		slot.drop_object()
		await _wait(5)
		_ok(ds.get_slot2_unit() == null and not ds.all_forced_options("melondsds").has(SLOT2_KEY),
			"paks/%s out: the option is the player's again" % id)


# ── restore/ ──────────────────────────────────────────────────────────────────

func _t_restore() -> void:
	var dir := ProjectSettings.globalize_path("user://ds_family_scratch")
	var ds := await _ds("nds_primitive")
	ds.core_directory = dir
	var pak := await _pak("nds_rumble_pak")
	(ds.get_node("Slot2") as XRToolsSnapZone).pick_up_object(pak)
	await _wait(5)
	var core := "melondsds"
	for was: Dictionary in [{"other": "1"}, {"other": "1", SLOT2_KEY: "solar1"}]:
		CoreOptionsStore.save_values(ds._resolve_dir(), core, was)
		ds._apply_forced_core_options(ds._resolve_dir(), core)
		_eq(str(CoreOptionsStore.load_values(ds._resolve_dir(), core).get(SLOT2_KEY, "")), "rumble-pak",
			"restore/the run has the Pak (%s before)" % was.get(SLOT2_KEY, "nothing"))
		ds._restore_displaced_options()
		var now := CoreOptionsStore.load_values(ds._resolve_dir(), core)
		_ok(now.get(SLOT2_KEY) == was.get(SLOT2_KEY) and str(now.get("other", "")) == "1",
			"restore/and the file has %s again after it" % was.get(SLOT2_KEY, "nothing"), str(now))
	_ok(ds._resolve_dir().begins_with(dir), "restore/all in a scratch folder", ds._resolve_dir())
	_remove_tree(dir)


func _remove_tree(dir: String) -> void:
	for sub in DirAccess.get_directories_at(dir):
		_remove_tree(dir.path_join(sub))
	for file in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)


# ── rumble/ ───────────────────────────────────────────────────────────────────

func _t_rumble() -> void:
	var ds := await _ds("nds_primitive")
	var pak := await _pak("nds_rumble_pak")
	var slot := ds.get_node("Slot2") as XRToolsSnapZone
	slot.pick_up_object(pak)
	await _wait(5)
	var pad := PadStub.new()
	_spawned.append(pad)
	add_child(pad)
	var ports: SystemPorts = ds._ports
	ports.controllers[0] = pad
	ds._started_with_rumble_pak = true
	ports.on_rumble(0, 0.0, 0.8)
	_ok(is_equal_approx(UnitShake.level_of(pak), 0.8) and is_equal_approx(pad.strong, 0.8), "rumble/the Pak shakes and the hand feels it")
	var body := pak.find_child("Body", false, false) as Node3D
	var rest := body.position if body != null else Vector3.ZERO
	var moved := false
	for i in 10:
		await get_tree().process_frame
		moved = moved or (body != null and not body.position.is_equal_approx(rest))
	_ok(moved, "rumble/its shell is seen to move")
	slot.drop_object()
	await _wait(5)
	_ok(UnitShake.level_of(pak) == 0.0 and body != null and body.position.length() < 0.0021, "rumble/pulled, it is still")
	ports.on_rumble(0, 0.0, 0.8)
	_ok(pad.strong == 0.0, "rumble/and the hand feels nothing of a Pak that is not there")
	ds._started_with_rumble_pak = false
	ports.on_rumble(0, 0.0, 0.5)
	_ok(is_equal_approx(pad.strong, 0.5), "rumble/a run started without one is passed on as before")
	ports.controllers[0] = null


# ── headset/ ──────────────────────────────────────────────────────────────────

func _t_headset() -> void:
	var hs := HEADSET.instantiate() as DsHeadset
	_place(hs)
	await _wait(10)
	var body := hs.get_node("Body") as RigidBody3D
	body.freeze = true
	var ears := hs.get_speaker_positions()
	_ok(ears.size() == 2 and ears[0] == ears[1], "headset/both channels are at its one ear")
	_ok(hs.microphone_position().distance_to(ears[0]) > 0.08, "headset/the microphone is at the arm's end")
	var ds := await _ds("nds_primitive")
	ds.global_position = hs.global_position + Vector3(0.4, 0.0, 0.0)
	_ok(ds.microphone_position().distance_to(ds.global_position) < 0.001, "headset/without it, the DS hears from where it is")
	var jack := ds.find_child("PhonesOut", true, false) as XRToolsSnapZone
	jack.pick_up_object(hs.get_node("PlugB0") as RcaPlug)
	await _wait(30)
	_ok(ds.microphone_position().distance_to(hs.microphone_position()) < 0.001, "headset/in its jack, the DS hears from the microphone")
	jack.drop_object()
	await _wait(30)
	_ok(ds.microphone_position().distance_to(ds.global_position) < 0.001, "headset/pulled, from the DS again")

	var cam := Camera3D.new()
	cam.position = Vector3(0.3, 1.6, 1.0)
	_spawned.append(cam)
	add_child(cam)
	cam.current = true
	hs.put_on(cam)
	await _wait(3)
	var ear := cam.to_local(hs.get_speaker_positions()[0])
	var mouth := cam.to_local(hs.microphone_position())
	_ok(ear.x < -0.07 and absf(ear.z - 0.09) < 0.005, "headset/worn, it is on the left ear", str(ear))
	_ok(mouth.z < ear.z - 0.07 and mouth.y < ear.y - 0.02 and mouth.x < -0.05,
		"headset/and its microphone is forward and down by the mouth, outside the cheek", str(mouth))
	var sp := ScenePersistence.new("ds_family_tests")
	var entry := sp.serialize_node(hs, 1, {hs: 1})
	_ok(str(entry.get("kind", "")) == "ds_headset" and bool((entry.get("body", {}) as Dictionary).get("worn", false)),
		"headset/saved as itself, worn", str(entry.get("kind")))
	hs.take_off()


# ── stylus/ ───────────────────────────────────────────────────────────────────

func _t_stylus() -> void:
	var s := STYLUS.instantiate() as LooseStylus
	_place(s)
	await _wait(5)
	_ok(s.is_in_group(Stylus.GROUP) and s.is_in_group("spawned"), "stylus/it pokes as a stylus does, and is the room's own")
	var nib := 0.0
	for n in s.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		nib = maxf(nib, ((s.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()).end.z)
	_ok(absf(nib - s.to_local(s.poke_tool_tip()).z) < 0.0002, "stylus/its tip is the end of its nib", "%.5f" % nib)
	var sp := ScenePersistence.new("ds_family_tests")
	var entry := sp.serialize_node(s, 1, {s: 1})
	_eq(str(entry.get("type", "")), "ds_stylus", "stylus/saved as itself")
	var back := sp.deserialize_object(entry)
	_ok(back is LooseStylus, "stylus/and loads back")
	if back != null:
		back.free()
	var card := str(SpawnCatalog.items_for("nds"))
	for spawn: String in ["ds_stylus", "ds_headset", "expansion:nds_rumble_pak", "expansion:nds_memory_expansion_pak"]:
		_ok(card.contains("\"%s\"" % spawn), "stylus/the DS's card offers %s" % spawn)
	_ok(card.contains("dsi_primitive") and card.contains("dsi_xl_primitive"), "stylus/and both DSis")
