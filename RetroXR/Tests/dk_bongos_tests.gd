## The DK Bongos (DkBongos): struck, clapped at and saved. Headless, no core: what
## the core would be sent is read off the pad's last frame.
##
##     "$godot" --headless --path RetroXR res://Tests/dk_bongos_tests.tscn
##
## Groups:
##   head/  a tip through each half of each head gives that half's button, is held
##          long enough for a core to see, sinks the head and lets go again
##   miss/  what is not a strike: from under, from beside, between the barrels, past
##          the edge, over the head without touching, with the touch option off
##   roll/  two hands on two heads, and a second strike on the same one
##   clap/  two empty hands brought together, and not: slowly, far off, over the heads
##   turn/  the same strikes with the drums turned and tipped
##   room/  its rows, its port on a GameCube, a save and a load
##   core/  what the core is told is in the socket, on a GameCube and on a Wii
extends "res://Tests/test_suite.gd"

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const BONGOS := "res://Scenes/Objects/controllers/gamecube/dk_bongos.tscn"
const BONGOS_SCENE := preload(BONGOS)

const A := 1 << ControllerBindings.JOYPAD_A
const B := 1 << ControllerBindings.JOYPAD_B
const X := 1 << ControllerBindings.JOYPAD_X
const Y := 1 << ControllerBindings.JOYPAD_Y
const R := 1 << ControllerBindings.JOYPAD_R2

const TOP := DkBongos.HEAD_TOP
const FAR := Vector3(0, 5, 0)

## RetroXR's Dolphin from v24: DolphinLibretro/Input.cpp, RETRO_DEVICE_GC_BONGOS.
const CORE_BONGOS := 3073
const PAD_ON_WII := 1537

var _drums: DkBongos = null
var _left: Node3D = null
var _right: Node3D = null
## Every bit sent since _forget().
var _seen := 0


func _ready() -> void:
	suite_tag = "bongos"
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[bongos] TIMED OUT")
		get_tree().quit(1))
	get_tree().current_scene = self
	var pref := AppPrefs.poke_controls
	AppPrefs.poke_controls = true
	_left = _hand("Left")
	_right = _hand("Right")
	_drums = BONGOS_SCENE.instantiate() as DkBongos
	_drums.freeze = true
	_drums.position = Vector3(0, 1, 0)
	add_child(_drums)
	await _frames(3)
	var hands: Array[Node3D] = [_left, _right]
	_drums.set_hands(hands)

	await _group_heads("head")
	await _group_miss()
	await _group_roll()
	await _group_clap()
	_drums.transform = Transform3D(Basis.from_euler(Vector3(0.5, 2.0, -0.3)), Vector3(1, 1.2, -2))
	await _group_heads("turn")
	_drums.queue_free()
	_drums = null
	await _frames(4)
	await _group_room()
	AppPrefs.poke_controls = pref
	_finish()


func _process(_delta: float) -> void:
	if is_instance_valid(_drums):
		_seen |= _drums._cur_btn


func _hand(label: String) -> Node3D:
	var hand := Node3D.new()
	hand.name = label
	var tip := Node3D.new()
	tip.name = "PokeTip"
	hand.add_child(tip)
	add_child(hand)
	hand.global_position = FAR
	return hand


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Put a hand at `at`, in the drums' frame, for one frame.
func _to(hand: Node3D, at: Vector3) -> void:
	hand.global_position = _drums.global_transform * at
	await _frames(2)


## Both hands well away and apart, every tap run out.
func _rest() -> void:
	_left.global_position = _drums.global_position + Vector3(-1, 3, 0)
	_right.global_position = _drums.global_position + Vector3(1, 3, 0)
	await get_tree().create_timer(DkBongos.TAP_SECONDS * 2.0).timeout
	await _frames(2)
	_seen = 0


## A tip from over `at` through the head's top and `under` it.
func _slap(hand: Node3D, x: float, z: float, under := 0.03) -> void:
	await _to(hand, Vector3(x, TOP + 0.05, z))
	await _to(hand, Vector3(x, TOP - under, z))


func _group_heads(tag: String) -> void:
	var h := DkBongos.HEAD_X
	for row: Array in [["left, front", -h, 0.03, B, "HeadLeft"], ["left, rear", -h, -0.03, Y, "HeadLeft"],
			["right, front", h, 0.03, A, "HeadRight"], ["right, rear", h, -0.03, X, "HeadRight"]]:
		await _rest()
		var head := _drums.find_child(row[4], true, false) as Node3D
		var at_rest := head.position.y
		await _slap(_right, row[1], row[2])
		_eq(_drums._cur_btn, row[3], "%s/%s" % [tag, row[0]])
		await get_tree().create_timer(DkBongos.TAP_SECONDS * 2.0).timeout
		_eq(_drums._cur_btn, row[3], "%s/%s is held while the hand is on it" % [tag, row[0]])
		_ok(head.position.y < at_rest - DkBongos.HEAD_PRESS * 0.5, "%s/%s sinks the head" % [tag, row[0]])
		await _to(_right, Vector3(row[1], TOP + 0.05, row[2]))
		await _frames(2)
		_eq(_drums._cur_btn, 0, "%s/%s lets go" % [tag, row[0]])
	await _rest()
	# In and out in two frames: still held long enough to be polled.
	await _to(_right, Vector3(h, TOP + 0.05, 0.03))
	_right.global_position = _drums.global_transform * Vector3(h, TOP - 0.01, 0.03)
	await get_tree().process_frame
	_right.global_position = _drums.global_transform * Vector3(h, TOP + 0.05, 0.03)
	var held := 0.0
	while held < 1.0:
		await get_tree().process_frame
		if _drums._cur_btn == 0:
			break
		held += get_process_delta_time()
	_ok(_seen == A and held > DkBongos.TAP_SECONDS * 0.6 and held < DkBongos.TAP_SECONDS * 2.0,
		"%s/a bounce is held for its tap" % tag, "sent %d for %.3f s" % [_seen, held])


func _group_miss() -> void:
	var h := DkBongos.HEAD_X
	await _rest()
	await _to(_right, Vector3(h, TOP - 0.05, 0))
	await _to(_right, Vector3(h, TOP + 0.05, 0))
	_eq(_seen, 0, "miss/up through the head, by a hand that jumped there")
	await _rest()
	await _to(_right, Vector3(h + 0.15, TOP - 0.03, 0))
	await _to(_right, Vector3(h, TOP - 0.03, 0))
	_eq(_seen, 0, "miss/in through the barrel's side")
	await _rest()
	await _slap(_right, 0.0, 0.0)
	_eq(_seen, 0, "miss/between the barrels")
	await _rest()
	await _slap(_right, h, DkBongos.HEAD_RADIUS + 0.01)
	_eq(_seen, 0, "miss/past the head's edge")
	await _rest()
	await _to(_right, Vector3(h, TOP + 0.05, 0))
	await _to(_right, Vector3(h, TOP + 0.01, 0))
	_eq(_seen, 0, "miss/a hand over the head")
	await _rest()
	AppPrefs.poke_controls = false
	await _slap(_right, h, 0.03)
	_eq(_seen, 0, "miss/with Press Controller Buttons by Touch off")
	AppPrefs.poke_controls = true


func _group_roll() -> void:
	var h := DkBongos.HEAD_X
	await _rest()
	await _slap(_left, -h, 0.03)
	await _slap(_right, h, 0.03)
	_eq(_drums._cur_btn, A | B, "roll/a hand on each head")
	_eq(_seen & R, 0, "roll/and no clap")
	await _rest()
	await _slap(_right, h, 0.03)
	await _to(_right, Vector3(h, TOP + 0.05, 0.03))
	await get_tree().create_timer(DkBongos.TAP_SECONDS * 2.0).timeout
	await _frames(2)
	_eq(_drums._cur_btn, 0, "roll/up between strikes")
	await _slap(_right, h, -0.03)
	_eq(_drums._cur_btn, X, "roll/a second strike, on the other half")


## Bring the hands together at `at` (the drums' frame), `steps` frames from 0.4 m apart to 0.08.
func _together(at: Vector3, steps: int) -> void:
	for i in steps + 1:
		var half := lerpf(0.2, 0.04, float(i) / steps)
		_left.global_position = _drums.global_transform * (at - Vector3(half, 0, 0))
		_right.global_position = _drums.global_transform * (at + Vector3(half, 0, 0))
		await get_tree().process_frame
	await _frames(2)


func _group_clap() -> void:
	var before := Vector3(0, 0.35, 0.2)
	await _rest()
	await _together(before, 2)
	_eq(_seen, R, "clap/two hands brought together")
	await get_tree().create_timer(DkBongos.TAP_SECONDS * 2.0).timeout
	await _frames(2)
	_eq(_drums._cur_btn, 0, "clap/one tap, not held while they stay together")
	await _rest()
	# At 1 cm a second, whatever the frame rate.
	var apart := 0.15
	while apart > 0.13:
		apart -= 0.01 * get_process_delta_time()
		_left.global_position = _drums.global_transform * (before - Vector3(apart * 0.5, 0, 0))
		_right.global_position = _drums.global_transform * (before + Vector3(apart * 0.5, 0, 0))
		await get_tree().process_frame
	_eq(_seen, 0, "clap/slowly is not one")
	await _rest()
	await _together(Vector3(0, 0.3, DkBongos.CLAP_EARSHOT + 0.5), 2)
	_eq(_seen, 0, "clap/out of earshot is not one")
	await _rest()
	await _to(_left, Vector3(-0.10, TOP + 0.05, 0))
	await _to(_right, Vector3(0.10, TOP + 0.05, 0))
	await _to(_left, Vector3(-0.05, TOP + 0.05, 0))
	await _to(_right, Vector3(0.05, TOP + 0.05, 0))
	_eq(_seen & R, 0, "clap/two hands over the heads are drumming")


## Socket 2 of `sys` announced again to a core that lists `devices` there.
func _core_told(sys: RetroSystem, devices: Array, want: int, label: String) -> void:
	var ports := sys.controller_ports()
	ports.controller_info = [{"port": 1, "controllers": devices, "current_id": -1}]
	ports.announce_cabinet_port(1)
	_eq(ports.controller_info[0]["current_id"], want, label)
	ports.controller_info = []


func _group_room() -> void:
	for id: String in ["gc", "wii"]:
		var spawns := (SpawnCatalog._PERIPHERALS[id] as Array).map(func(r: Dictionary) -> String: return str(r["spawn"]))
		_ok(spawns.has("dk_bongos"), "room/on the %s card" % id)

	const SLOT := "__bongos_selftest"
	var slot_file := "user://scenes/arcade/%s.json" % SLOT
	var gc := SYSTEM_SCENE.instantiate() as RetroSystem
	gc.systemid = "gc"
	add_child(gc)
	gc.add_to_group("spawned")
	var drums := BONGOS_SCENE.instantiate() as DkBongos
	drums.position = Vector3(0, 1, 1)
	add_child(drums)
	await _frames(6)
	gc.restore_controller_plug(1, drums.get_plug())
	await _frames(4)
	_eq([drums.get_connected_system(), drums.get_port_index()], [gc, 1], "room/its plug goes in a GameCube's socket")
	_core_told(gc, [{"name": "GameCube Controller", "id": 1}, {"name": "DK Bongos", "id": CORE_BONGOS}],
		CORE_BONGOS, "core/a GameCube is told of bongos, not of a standard pad")
	_core_told(gc, [{"name": "GameCube Controller", "id": 1}], 1, "core/one that lists none is told of a pad")
	var wii := SYSTEM_SCENE.instantiate() as RetroSystem
	wii.systemid = "wii"
	wii.position = Vector3(3, 0, 0)
	add_child(wii)
	var on_wii := BONGOS_SCENE.instantiate() as DkBongos
	on_wii.position = Vector3(3, 1, 1)
	add_child(on_wii)
	await _frames(6)
	# Its GameCube sockets are behind a door.
	wii.get_model().call("_on_ctrl_flap_moved", 90.0)
	await _frames(2)
	wii.restore_controller_plug(1, on_wii.get_plug())
	await _frames(4)
	_core_told(wii, [{"name": "WiiMote", "id": 1}, {"name": "GameCube Controller", "id": PAD_ON_WII},
		{"name": "DK Bongos", "id": CORE_BONGOS}], CORE_BONGOS, "core/so is a Wii")
	_core_told(wii, [{"name": "WiiMote", "id": 1}, {"name": "GameCube Controller", "id": PAD_ON_WII}],
		PAD_ON_WII, "core/a Wii that lists none is told of a GameCube pad")
	on_wii.queue_free()
	wii.queue_free()
	await _frames(4)

	var sp := ScenePersistence.new("arcade")
	_ok(sp.save_slot(self, SLOT), "room/the room saves")
	sp.clear_scene(self)
	for i in 20:
		await get_tree().physics_frame
	await sp.load_slot_async(self, SLOT)
	for i in 40:
		await get_tree().physics_frame
	var back: Array = get_tree().get_nodes_in_group("spawned").filter(func(n: Node) -> bool: return n is DkBongos)
	_ok(back.size() == 1 and (back[0] as DkBongos).get_connected_system() != null
		and (back[0] as DkBongos).get_port_index() == 1, "room/and the drums come back in their socket")
	sp.clear_scene(self)
	for i in 10:
		await get_tree().physics_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot_file))
