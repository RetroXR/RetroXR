## The console makers' own special controllers (ConsoleController), one class for all of them.
##
##     "$godot" --headless --path RetroXR res://Tests/console_controller_tests.tscn
##
## card/    each platform's card offers its own, and no other's.
## shell/   every kind: its parts, their bits and travel, its cord, its slot for a memory unit.
## map/     what a hand's buttons and sticks become.
## hand/    what a hand takes hold of: sticks, wheel, knobs, crank, ball.
## slide/   the switches: turbo, 2 and 6 buttons, what a ball is read as.
## keys/    the keypads' keys reach the core as its keyboard's.
## port/    each seats in its own console and is announced by the name the core has for it.
## save/    a saved room brings back each kind and its switches.
##
## Exits 0 when everything passes, 1 otherwise.
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 246
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const ROOM := "__console_controller_tests"
const CARDS := {"dreamcast": ["dc_arcade_stick", "dc_twin_stick", "dc_fishing", "dc_race"], "saturn": ["saturn_mission_us", "saturn_mission_jp", "saturn_racer_us", "saturn_racer_hss0115", "saturn_racer_hss0141"],
	"colecovision": ["coleco_super_action", "coleco_wheel", "coleco_roller"],
	"tg16": ["pce_avenue6", "pce_arcade6"], "supergrafx": ["pce_avenue6", "pce_arcade6"], "atarijaguar": ["jaguar_pro"],
	"mastersystem": ["sms_paddle", "sms_sports_us", "sms_sports_jp"],
	"atari2600": ["a2600_driving", "a2600_trakball", "a2600_keypad", "a2600_kids"]}
## What each core lists on a port (its own controller info).
const LISTS := {
	"dreamcast": [["Controller", 1], ["Arcade Stick", 0x401], ["Twin Stick", 0x201], ["Saturn Twin-Stick", 0x301], ["Fishing Controller", 0x601], ["Race Controller", 0x801]],
	"saturn": [["Control Pad", 1], ["Arcade Racer", 0x205], ["Mission Stick", 0x305], ["Dual Mission Sticks", 0x405]],
	"mastersystem": [["MS Joypad 2 Button", 0x101], ["MS Paddle Control", 0x105], ["MS Sports Pad", 0x205]],
	"atari2600": [["Automatic", 1], ["Joystick", 0x101], ["Paddles", 0x201], ["Driving", 0x301], ["Keyboard", 0x401], ["TrakBall", 0x501]],
	"tg16": [["PCE Joypad", 1], ["PCE Mouse", 2]], "atarijaguar": [["Joypad", 1]],
	"colecovision": [["ColecoVision Controller", 1]]}
const IDS := {"dc_arcade_stick": 0x401, "dc_twin_stick": 0x201, "dc_fishing": 0x601, "dc_race": 0x801, "saturn_mission_us": 0x305,
	"saturn_mission_jp": 0x305, "sms_paddle": 0x105, "sms_sports_us": 0x205, "sms_sports_jp": 0x205, "a2600_driving": 0x301,
	"a2600_trakball": 0x501, "a2600_keypad": 0x401, "a2600_kids": 0x401, "pce_avenue6": 1, "pce_arcade6": 1, "jaguar_pro": 1,
	"saturn_racer_us": 0x205, "saturn_racer_hss0115": 0x205, "saturn_racer_hss0141": 0x205, "coleco_super_action": 1, "coleco_wheel": 1, "coleco_roller": 1}
const HAND_SRC := """extends Node3D
var inputs := {}
func get_float(n: String) -> float: return float(inputs.get(n, 0.0))
func get_vector2(n: String) -> Vector2: return inputs.get(n, Vector2.ZERO)
"""

var _spawned: Array = []
var _hand_script := GDScript.new()


func _ready() -> void:
	suite_tag = "console_controller"
	get_tree().create_timer(280.0).timeout.connect(func() -> void:
		print("[console_controller] FAIL  timed out")
		get_tree().quit(1))
	_hand_script.source_code = HAND_SRC
	_hand_script.reload()
	_card()
	await _shell()
	await _map()
	await _hand()
	await _slide()
	await _keys()
	await _port()
	await _saved_room()
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _put(node: Node3D, at: Vector3) -> Node3D:
	node.position = at
	if node is RigidBody3D:
		(node as RigidBody3D).freeze = true
	add_child(node)
	_spawned.append(node)
	await _wait(4)
	return node


func _clear() -> void:
	for n: Variant in _spawned:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_spawned.clear()
	await _wait(20)


func _pad(kind: String, at := Vector3(0.4, 1.0, 0.4)) -> ConsoleController:
	return await _put(ConsoleController.make(kind), at) as ConsoleController


func _console(systemid: String) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = systemid
	sys.core_start_stand_in = func() -> void: pass
	return await _put(sys, Vector3(0, 1, 0)) as RetroSystem


## A pad in its own console's port.
func _seated(kind: String, port := 0) -> ConsoleController:
	var pad := await _pad(kind)
	var sys := await _console(pad.systemid)
	sys.restore_controller_plug(port, pad.get("_cable_plug"))
	await _secs(0.4)
	return pad


func _hand_node() -> Node3D:
	var hand := Node3D.new()
	hand.set_script(_hand_script)
	return await _put(hand, Vector3(5, 5, 5)) as Node3D


## Put a hand's fingertip somewhere.
func _tip(hand: Node3D, at: Vector3) -> void:
	hand.global_position += at - PokeTip._tip_of_now(hand)


func _bit(b: int) -> int:
	return 1 << b


func _sent(pad: ConsoleController, btn: int, l := Vector2.ZERO, r := Vector2.ZERO) -> Dictionary:
	var k := float(RetroController.ANALOG_SCALE)
	pad._send_joypad(btn, int(l.x * k), int(l.y * k), int(r.x * k), int(r.y * k))
	return pad.last_sent


func _card() -> void:
	for systemid: String in CARDS:
		var got: Array = []
		for row: Dictionary in SpawnCatalog.items_for(systemid):
			if str(row.get("spawn", "")).begins_with(ConsoleController.SPAWN_PREFIX):
				got.append(str(row["spawn"]).substr(ConsoleController.SPAWN_PREFIX.length()))
		_eq(got, CARDS[systemid], "card/%s offers its own" % systemid)
	_eq(SpawnCatalog.items_for("snes").filter(func(r: Dictionary) -> bool:
		return str(r.get("spawn", "")).begins_with(ConsoleController.SPAWN_PREFIX)).size(), 0, "card/the Super NES offers none of them")


func _shell() -> void:
	for kind: String in ConsoleController.kinds():
		var pad := await _pad(kind)
		var spec := pad.spec()
		var rows: Dictionary = spec["buttons"]
		var anim: ControlAnimator = pad.get("_anim")
		_eq(anim.buttons.size(), rows.size(), "shell/%s: every button is there" % kind)
		var wrong: Array = []
		for e: Dictionary in anim.buttons:
			if float(e["depth"]) < 0.0004 or float(e["depth"]) > 0.0025 or absf((e["dir"] as Vector3).length() - 1.0) > 0.02:
				wrong.append(e)
		_eq(wrong, [], "shell/%s: and goes in by a real travel" % kind)
		_eq((pad.get("_by_node") as Dictionary).size(), (spec.get("handles", []) as Array).size(), "shell/%s: what a hand takes is there" % kind)
		_eq((pad.get("_slides") as Dictionary).size(), (spec.get("slides", []) as Array).size(), "shell/%s: and its switches" % kind)
		var frame: Variant = pad.call("_part", "Base") if pad.call("_part", "Base") != null else pad.call("_part", "Body")
		var body := ControlPoke._contact_mesh(frame) if frame != null else null
		var solid := ((pad.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D).size
		_ok(body != null and (body.get_aabb().size - solid).abs().x < 0.012 and (body.get_aabb().size - solid).abs().z < 0.012,
			"shell/%s: the body fills its collision box" % kind, "%s in %s" % [body.get_aabb().size if body != null else null, solid])
		var plug := pad.get("_cable_plug") as ControllerPlug
		_ok(is_instance_valid(plug) and plug.cable_anchor.z < 0.0, "shell/%s: a plug on its cord" % kind)
		_eq(VmuPort.hosts_slots(pad), kind in ["dc_arcade_stick", "dc_twin_stick", "dc_race"], "shell/%s: a memory unit's slot only where the real one has it" % kind)
		await _clear()


func _map() -> void:
	var stick := await _seated("dc_arcade_stick")
	_eq(_sent(stick, _bit(ConsoleController._R2))["btn"], _bit(ConsoleController._R), "map/the arcade stick's C from the right trigger")
	var out := _sent(stick, 0, Vector2(0.0, -1.0))
	_eq([out["btn"], out["aly"]], [_bit(ConsoleController._UP), 0], "map/the arcade stick is a D-pad")
	await _clear()
	var twin := await _seated("dc_twin_stick")
	out = _sent(twin, _bit(ConsoleController._A) | _bit(ConsoleController._UP), Vector2(0, -1), Vector2(1, 0))
	_eq([out["btn"], out["aly"] < -30000, out["arx"] > 30000], [0, true, true], "map/the Twin Stick's two, and no face buttons")
	await _clear()
	var wheel := await _seated("dc_race")
	_eq(_sent(wheel, _bit(ConsoleController._X))["btn"], _bit(ConsoleController._UP), "map/the wheel's + from X")
	out = _sent(wheel, _bit(ConsoleController._R2))
	_eq([out["r2"], out["btn"]], [1.0, _bit(ConsoleController._R2)], "map/its right lever, in full from a key")
	# Its own frames, unheld, would steer it back.
	wheel.set_process(false)
	var until := Time.get_ticks_msec() + 900
	while Time.get_ticks_msec() < until:
		out = _sent(wheel, _bit(ControllerBindings.JOYPAD_LEFT))
		await _wait(1)
	_ok(int(out["alx"]) < -30000, "map/an arrow steers it", str(out))
	await _clear()
	var rod := await _seated("dc_fishing")
	out = _sent(rod, _bit(ConsoleController._R2))
	_eq([out["r2"], absf(float(out["l2"]) - 0.5) < 0.02], [1.0, true], "map/the reel turns; the rod at rest")
	await _clear()
	var mission := await _seated("saturn_mission_us")
	until = Time.get_ticks_msec() + 1600
	while Time.get_ticks_msec() < until:
		out = _sent(mission, _bit(ConsoleController._R3), Vector2.ZERO, Vector2(0, -1))
		await _wait(1)
	var held := _sent(mission, 0)
	_ok(int(held["ary"]) > 30000 and int(held["btn"]) == 0, "map/the Mission Stick's throttle stays where it is put", str(held))
	await _clear()
	var paddle := await _seated("sms_paddle")
	for i in 40:
		out = _sent(paddle, _bit(ConsoleController._A), Vector2(1, 0))
		await _wait(1)
	var there := int(out["alx"])
	out = _sent(paddle, 0)
	_ok(there > 3000 and int(out["alx"]) == there and int(out["btn"]) == 0, "map/the paddle stays where it is turned", "%d then %s" % [there, out])
	await _clear()


func _hand() -> void:
	var stick := await _seated("dc_arcade_stick")
	var hand := await _hand_node()
	stick.set_hands([hand] as Array[Node3D])
	var ball: ControlHandles.Handle = stick.get("_by_node")["Stick"]
	var top := ball.node.global_transform * ball.points[1]
	_tip(hand, top)
	await _wait(2)
	hand.get("inputs")["trigger"] = 1.0
	await _wait(2)
	_ok(ball.held(), "hand/a trigger on the ball top takes it")
	_tip(hand, top + Vector3(0.05, 0, 0))
	await _wait(20)
	_eq(stick.last_sent["btn"], _bit(ControllerBindings.JOYPAD_RIGHT), "hand/led right, it is RIGHT")
	_ok(ball.node.basis.y.x > 0.1, "hand/and leans right", str(ball.node.basis.y))
	hand.get("inputs")["trigger"] = 0.0
	await _wait(30)
	_ok(not ball.held() and stick.last_sent["btn"] == 0 and absf(ball.node.basis.y.x) < 0.02, "hand/let go, it springs back", str(stick.last_sent))
	await _clear()

	var twin := await _seated("dc_twin_stick")
	hand = await _hand_node()
	twin.set_hands([hand] as Array[Node3D])
	var grip: ControlHandles.Handle = twin.get("_by_node")["StickR"]
	top = grip.node.global_transform * grip.points[1]
	_tip(hand, top)
	await _wait(2)
	_ok((twin.get("_handles") as ControlHandles).refuses_pickup(hand), "hand/a grip on a Twin Stick's stick does not pick it up")
	hand.get("inputs").merge({"grip": 1.0, "trigger": 1.0})
	await _wait(2)
	_tip(hand, top + Vector3(0, 0, -0.05))
	await _wait(3)
	_eq([twin.last_sent["btn"], int(twin.last_sent["ary"]) < -30000, twin.last_sent["aly"]], [_bit(ConsoleController._R2), true, 0],
		"hand/it leans that stick, and the hand's trigger is its trigger")
	_tip(hand, top + Vector3(3, 0, 0))
	await _wait(3)
	_ok(not grip.held(), "hand/pulled away, the hand lets go")
	await _clear()

	var race := await _seated("dc_race")
	hand = await _hand_node()
	race.set_hands([hand] as Array[Node3D])
	var wheel: ControlHandles.Handle = race.get("_by_node")["Wheel"]
	var hub := wheel.frame() * wheel.rest.origin
	_tip(hand, hub + Vector3(wheel.ring, 0, 0))
	await _wait(2)
	hand.get("inputs").merge({"grip": 1.0, "trigger": 0.5})
	await _wait(2)
	for i in 10:
		_tip(hand, hub + Vector3(wheel.ring, 0, 0).rotated(Vector3.BACK, -PI / 4.0 * (i + 1) / 10.0))
		await _wait(1)
	await _wait(2)
	_ok(absf(float(race.last_sent["alx"]) / 32767.0 - 0.5) < 0.03, "hand/the wheel turned 45 degrees right is half lock", str(race.last_sent))
	_ok(absf(float(race.last_sent["r2"]) - 0.5) < 0.01 and float(race.last_sent["l2"]) == 0.0, "hand/that hand's trigger is the right lever, by as much", str(race.last_sent))
	hand.get("inputs")["grip"] = 0.0
	await _wait(60)
	_ok(absi(int(race.last_sent["alx"])) < 700, "hand/the wheel comes back", str(race.last_sent))
	await _clear()

	var driving := await _seated("a2600_driving")
	hand = await _hand_node()
	driving.set_hands([hand] as Array[Node3D])
	var knob: ControlHandles.Handle = driving.get("_by_node")["Knob"]
	_tip(hand, knob.node.global_transform * (Vector3.UP * 0.01))
	await _wait(2)
	hand.get("inputs")["trigger"] = 1.0
	await _wait(2)
	var counts := 0.0
	for i in 90:
		if i < 40:
			hand.rotate_y(-PI / 40.0)
			_tip(hand, knob.node.global_transform * (Vector3.UP * 0.01))
		await _wait(1)
	_ok(absf(knob.angle - PI) < 0.05, "hand/the driving knob goes with the twist", str(knob.angle))
	driving.set("_owed", 0.0)
	driving.set("_since", 0.0)
	# One core frame at a time, as Stella adds it up: a / 512 + 1 going right.
	knob.turned = PI / 8.0
	for i in 40:
		var axis := int(float(driving.call("_spin", 0.0, ConsoleController.CORE_FRAME)) * 32767.0)
		knob.turned = 0.0
		if absi(axis) > 3276:
			counts += axis / 512 + 1
	_ok(absf(counts - 256.0) < 9.0, "hand/an eighth of half a turn is one of Stella's steps", str(counts))
	await _clear()

	var rod := await _seated("dc_fishing")
	hand = await _hand_node()
	rod.set_hands([hand] as Array[Node3D])
	var crank: ControlHandles.Handle = rod.get("_by_node")["Crank"]
	_tip(hand, crank.node.global_transform * crank.points[0])
	await _wait(2)
	hand.get("inputs")["trigger"] = 1.0
	await _wait(2)
	var reel := 0.0
	for i in 30:
		var at := crank.frame() * (crank.rest.origin + crank.points[0].rotated(Vector3.RIGHT, -0.2 * i))
		_tip(hand, at)
		await _wait(1)
		reel = maxf(reel, float(rod.last_sent.get("r2", 0.0)))
	_ok(crank.held() and crank.angle > 4.0 and reel > 0.2, "hand/the reel is led round by its knob", "%s rad, %s" % [crank.angle, reel])
	await _clear()

	var pad := await _seated("a2600_trakball")
	hand = await _hand_node()
	pad.set_hands([hand] as Array[Node3D])
	var track: ControlHandles.Handle = pad.get("_by_node")["Ball"]
	top = track.node.global_position + Vector3.UP * track.radius
	var dx := 0
	for i in 20:
		_tip(hand, top + Vector3(-0.01 + 0.001 * i, 0, 0))
		await _wait(1)
		dx += int(pad.last_sent.get("dx", 0))
	_ok(dx > 50 and dx < 110, "hand/a finger over the ball rolls it that way", str(dx))
	pad.set_switch("ModeSwitch", false)
	_eq([Array(pad.device_names), Array((pad.get("_cable_plug") as ControllerPlug).device_names)], [["joystick"], ["joystick"]], "hand/switched to JOYSTICK, it is one")
	track.roll = Vector2(0.01, 0)
	_eq(_sent(pad, 0)["btn"], _bit(ControllerBindings.JOYPAD_RIGHT), "hand/and the ball its four ways")
	await _clear()


func _slide() -> void:
	var pad := await _seated("pce_arcade6")
	var sys: RetroSystem = pad.get_connected_system()
	_eq(sys.all_forced_options("mednafen_pce").get("pce_default_joypad_type_p1"), "6 Buttons", "slide/the core starts the port with six")
	pad.set_switch("Mode", false)
	_eq(sys.all_forced_options("mednafen_pce").get("pce_default_joypad_type_p1"), "2 Buttons", "slide/or two")
	_ok(sys.all_forced_options("mednafen_supergrafx").has("sgx_default_joypad_type_p1") and sys.all_forced_options("mednafen_pce_fast").has("pce_fast_default_joypad_type_p1"), "slide/each PC Engine core by its own key")
	_ok(not sys.all_forced_options("mednafen_pce").has("pce_default_joypad_type_p2"), "slide/an empty port is the player's own")
	sys.is_powered_on = true
	var pressed := 0
	_sent(pad, 0)
	pad.set_switch("Mode", true)
	for i in 60:
		pressed |= int(_sent(pad, 0)["btn"])
		await _wait(1)
	_eq([pressed, int(_sent(pad, 0)["btn"])], [_bit(ConsoleController._L2), 0], "slide/thrown while it runs, one press of the core's own switch")
	sys.is_powered_on = false
	pad.set_switch("TurboI", true)
	var seen := {}
	for i in 60:
		seen[int(_sent(pad, _bit(ConsoleController._A) | _bit(ConsoleController._B))["btn"])] = true
		await _secs(0.012)
	_eq(seen.size(), 2, "slide/turbo on I beats I and not II")
	_ok(seen.has(_bit(ConsoleController._B)) and seen.has(_bit(ConsoleController._A) | _bit(ConsoleController._B)), "slide/II held through it", str(seen))
	var slide := (pad.get("_slides") as Dictionary)["TurboI"] as VRSlider
	slide.set_value(0.0)
	_eq(pad.switches["TurboI"], false, "slide/the knob itself throws it")
	await _clear()


func _keys() -> void:
	for kind: String in ["a2600_keypad", "jaguar_pro"]:
		for port in 2:
			var pad := await _seated(kind, port)
			var codes: Array = pad.spec()["codes"][port]
			pad._send_joypad(0, 0, 0, 0, 0)
			pad._deliver_joypad({"btn": 1 << ConsoleController.KEY_SHIFT, "alx": 0, "aly": 0, "arx": 0, "ary": 0})
			_eq([pad.last_sent["btn"], pad.last_sent["keys"], pad.get("_keys_down"), pad.get("_keys_port")], [0, 1, 1, port],
				"keys/%s in port %d: its first is the core's key %d" % [kind, port + 1, codes[0]])
			await _clear()


func _port() -> void:
	for kind: String in ConsoleController.kinds():
		var pad := await _seated(kind)
		var ports := (pad.get_connected_system() as RetroSystem).controller_ports()
		_ok(ports.controllers[0] == pad and pad.get_port_index() == 0, "port/%s: it seats" % kind)
		var list: Array = []
		for row: Array in LISTS[pad.systemid]:
			list.append({"name": row[0], "id": row[1]})
		ports.controller_info = [{"port": 0, "controllers": list}]
		_eq(ports.core_device_id(1, 0, RetroSystem.device_names_of(pad.get("_cable_plug"))), IDS[kind], "port/%s: the core is told what it is" % kind)
		await _clear()


func _saved_room() -> void:
	var at := -2.0
	for kind: String in ConsoleController.kinds():
		var pad := await _pad(kind, Vector3(at, 1.0, 0.4))
		if kind == "pce_avenue6":
			pad.set_switch("TurboII", true)
		at += 0.4
	var saves := ScenePersistence.new(ROOM)
	saves.save_slot(self, "a")
	ScenePersistence.flush_pending_writes()
	await _wait(10)
	await _clear()
	saves.load_slot_async(self, "a")
	await _secs(8.0)
	var back: Array = []
	var turbo := false
	for n: Node in get_tree().get_nodes_in_group("spawned"):
		_spawned.append(n)
		if n is ConsoleController:
			back.append((n as ConsoleController).kind)
			if (n as ConsoleController).kind == "pce_avenue6":
				turbo = (n as ConsoleController).switches.get("TurboII", false)
	back.sort()
	var want := ConsoleController.kinds()
	want.sort()
	_eq(back, want, "save/every kind comes back as itself")
	_ok(turbo, "save/and its switches as they stood")
	saves.delete_slot("a")
	await _clear()
