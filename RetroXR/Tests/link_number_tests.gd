## Link number self-tests -- each linked PS2 and Dreamcast gets its own number.
##
##     "$godot" --headless --path RetroXR res://Tests/link_number_tests.tscn
##
## Exits 0 when everything passes, 1 otherwise.
##
## The PS2 fork's pcsx2_link_console and flycast's reicast_bba_link_mac name the
## console on a link (i.LINK ID, adapter MAC). Two cabled consoles on the same
## number share an identity, and flycast's "random" differs on every peer. The
## number is LinkBusSweep.console_number: ordered by net_id, which every netplay
## peer shares, then tree order for machines with none.
extends "res://Tests/test_suite.gd"

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")

var _spawned: Array[Node] = []
var _dir := ""


func _ready() -> void:
	suite_tag = "linknum"
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[linknum] TIMEOUT")
		get_tree().quit(1))
	_dir = OS.get_user_data_dir().path_join("__link_number_selftest")
	_test_options()
	await _test_offline_order()
	await _test_net_id_order()
	await _test_pinned_before_load()
	_remove_dir(_dir)
	_finish()


func _test_options() -> void:
	_eq(ForcedCoreOptions.link_console("pcsx2", "ps2", 3), {"pcsx2_link_console": "3"},
		"options/ PS2 fork takes the number")
	_eq(ForcedCoreOptions.link_console("flycast", "dreamcast", 2), {"reicast_bba_link_mac": "2"},
		"options/ flycast takes a fixed MAC, never random")
	_eq(ForcedCoreOptions.link_console("flycast", "naomi", 2), {}, "options/ not an arcade board")
	_eq(ForcedCoreOptions.link_console("play", "ps2", 2), {}, "options/ not another PS2 core")
	_eq(ForcedCoreOptions.link_console("pcsx2", "ps2", 40), {"pcsx2_link_console": "16"},
		"options/ clamped to the core's range")
	_eq(ForcedCoreOptions.link_console("dolphin", "gc", 3), {"dolphin_gc_sp1_link_address": "3"},
		"options/ Dolphin GameCube takes a fixed address, never random")
	_eq(ForcedCoreOptions.link_console("dolphin", "gc", 8), {"dolphin_gc_sp1_link_address": "8"},
		"options/ Dolphin's top address is 8")
	_eq(ForcedCoreOptions.link_console("dolphin", "gc", 9), {"dolphin_gc_sp1_link_address": "1"},
		"options/ Dolphin wraps past 8")
	_eq(ForcedCoreOptions.link_console("dolphin", "gc", 16), {"dolphin_gc_sp1_link_address": "8"},
		"options/ and 16 wraps to 8")
	_eq(ForcedCoreOptions.link_console("dolphin", "wii", 2), {}, "options/ not a Wii")


func _test_offline_order() -> void:
	var a := await _console("ps2", "PS2_A")
	var b := await _console("ps2", "PS2_B")
	var c := await _console("dreamcast", "DC_C")
	var gc := await _console("gc", "GC")
	var d := await _console("dreamcast", "DC_D")
	_eq(LinkBusSweep.console_number(a), 1, "offline/ first PS2 is 1")
	_eq(LinkBusSweep.console_number(b), 2, "offline/ second PS2 is 2")
	_eq(LinkBusSweep.console_number(c), 1, "offline/ Dreamcasts count on their own")
	_eq(LinkBusSweep.console_number(d), 2, "offline/ second Dreamcast is 2")
	_eq(a.all_forced_options("pcsx2").get("pcsx2_link_console"), "1", "offline/ PS2 A pins 1")
	_eq(b.all_forced_options("pcsx2").get("pcsx2_link_console"), "2", "offline/ PS2 B pins 2")
	_eq(c.all_forced_options("flycast").get("reicast_bba_link_mac"), "1", "offline/ DC C pins 1")
	_eq(d.all_forced_options("flycast").get("reicast_bba_link_mac"), "2", "offline/ DC D pins 2")
	_ok(not gc.all_forced_options("dolphin").has("pcsx2_link_console")
		and not gc.all_forced_options("dolphin").has("reicast_bba_link_mac"),
		"offline/ a GameCube pins neither PS2 nor Dreamcast option")
	_eq(gc.all_forced_options("dolphin").get("dolphin_gc_sp1_link_address"), "1",
		"offline/ the lone GameCube pins address 1")
	var gc2 := await _console("gc", "GC_2")
	_eq(gc2.all_forced_options("dolphin").get("dolphin_gc_sp1_link_address"), "2",
		"offline/ a second GameCube pins 2")
	_ok(not a.all_forced_options("pcsx2").has("dolphin_gc_sp1_link_address"),
		"offline/ a PS2 pins no Dolphin address")
	await _clear()


## Two peers can hold the same machines in a different tree order; the shared
## net_id decides, so both count the same.
func _test_net_id_order() -> void:
	var a := await _console("ps2", "Net_A")
	var b := await _console("ps2", "Net_B")
	var c := await _console("ps2", "Net_C")
	a.set_meta("net_id", 40)
	b.set_meta("net_id", 7)
	c.set_meta("net_id", 22)
	var want := {a: 3, b: 1, c: 2}
	_eq(_numbers([a, b, c]), want, "net/ ordered by net_id, not spawn order")
	move_child(a, 0)
	move_child(c, 0)
	_eq(_numbers([a, b, c]), want, "net/ a peer with another tree order counts the same")
	var e := await _console("ps2", "Net_E")
	_eq(LinkBusSweep.console_number(e), 4, "net/ a machine with no net_id comes after")
	_eq(_numbers([a, b, c]), want, "net/ and moves no other number")
	var nums := {}
	for m: Node in [a, b, c, e]:
		nums[LinkBusSweep.console_number(m)] = true
	_eq(nums.size(), 4, "net/ every number distinct")
	await _clear()


## The number is written to the core's .opt with the other pins, which every
## start (offline and net_start_core) does before StartContent.
func _test_pinned_before_load() -> void:
	_remove_dir(_dir)
	DirAccess.make_dir_recursive_absolute(_dir)
	var a := await _console("ps2", "Opt_A")
	var b := await _console("ps2", "Opt_B")
	b._apply_forced_core_options(_dir, "pcsx2")
	_eq(str(CoreOptionsStore.load_values(_dir, "pcsx2").get("pcsx2_link_console", "")), "2",
		"opt/ PS2 B's .opt says 2 before its core loads")
	a._apply_forced_core_options(_dir, "pcsx2")
	_eq(str(CoreOptionsStore.load_values(_dir, "pcsx2").get("pcsx2_link_console", "")), "1",
		"opt/ PS2 A rewrites it to 1 for its own load")
	var dc := await _console("dreamcast", "Opt_DC")
	dc._apply_forced_core_options(_dir, "flycast")
	_eq(str(CoreOptionsStore.load_values(_dir, "flycast").get("reicast_bba_link_mac", "")), "1",
		"opt/ flycast's .opt holds a fixed MAC")
	var gc := await _console("gc", "Opt_GC")
	gc._apply_forced_core_options(_dir, "dolphin")
	_eq(str(CoreOptionsStore.load_values(_dir, "dolphin").get("dolphin_gc_sp1_link_address", "")), "1",
		"opt/ dolphin's .opt holds a fixed address")
	await _clear()


func _numbers(machines: Array) -> Dictionary:
	var out := {}
	for m: Node in machines:
		out[m] = LinkBusSweep.console_number(m)
	return out


func _console(systemid: String, label: String) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = systemid
	sys.name = label
	sys.position = Vector3(_spawned.size() * 2.0, 1, 0)
	sys.freeze = true
	add_child(sys)
	_spawned.append(sys)
	await _wait(30)
	return sys


func _clear() -> void:
	for n in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	_spawned.clear()
	await _wait(5)


func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _remove_dir(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for sub in DirAccess.get_directories_at(path):
		_remove_dir(path.path_join(sub))
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)
