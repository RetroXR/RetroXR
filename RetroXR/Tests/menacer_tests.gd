## Menacer self-tests -- the gun and its receiver on a real Genesis, against the
## device lists Genesis Plus GX declares. Headless, no core, no ROM: what the core
## is told of the port is read off the port table (`current_id`), what the gun
## sends off the gun's own record of its gate (`sent`).
##
##     "$godot" --headless --path RetroXR res://Tests/menacer_tests.tscn
##     "$godot" --headless --path RetroXR res://Tests/menacer_tests.tscn -- --only=gate
##
## Groups:
##   port/   the receiver's plug fits a Genesis's sockets; in socket 2 it is Genesis
##           Plus GX's "MD Menacer" (516), in socket 1 NOTHING (no Menacer there)
##   pair/   the gun pairs with the nearest seated receiver and drives its port; it
##           never pairs with a Super Scope's receiver, nor a Super Scope with its
##   gate/   a wall, turned away, too far, behind the receiver, or ASLEEP after 30 s
##           unused: the console hears no button and the aim off the screen; a press
##           wakes it
##   buttons/ the three buttons are caps: top AUX_A (the core's B), middle AUX_B (C),
##           bottom START, pressed square to the front grip's face; the trigger turns
##   parts/  the stock and the sight on and off, the four variants
##   bay/    six AAA cells, its supply dead with none in
##   save/   the gun (its parts) and the receiver (its socket) are written, validate
##           and come back
##   spawn/  the Genesis card offers the gun, its receiver and AAA cells, and each
##           token builds its object
extends "res://Tests/test_suite.gd"

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const GUN_SCENE := preload("res://Scenes/Objects/peripherals/menacer.tscn")
const RX_SCENE := preload("res://Scenes/Objects/peripherals/menacer_receiver.tscn")
const SS_RX_SCENE := preload("res://Scenes/Objects/peripherals/super_scope_receiver.tscn")
const SS_SCENE := preload("res://Scenes/Objects/peripherals/super_scope.tscn")

const NONE := 0
const MENACER := 516

## Genesis Plus GX's ports as it declares them (libretro/libretro.c,
## retro_set_environment), abridged: the Menacer and the Justifiers on its second
## port only, the Light Phaser on both.
const GPGX_PORTS: Array = [
	{"port": 0, "controllers": [{"name": "Joypad Auto", "id": 1}, {"name": "Joypad Port Empty", "id": 0},
		{"name": "MD Joypad 3 Button", "id": 257}, {"name": "MS Light Phaser", "id": 260}]},
	{"port": 1, "controllers": [{"name": "Joypad Auto", "id": 1}, {"name": "Joypad Port Empty", "id": 0},
		{"name": "MD Joypad 3 Button", "id": 257}, {"name": "MD Menacer", "id": 516},
		{"name": "MD Justifiers", "id": 772}, {"name": "MS Light Phaser", "id": 260}]},
]

const RX_AT := Vector3(0.6, 1.3, 0.0)
const GUN_AT := Vector3(0.6, 1.25, 2.0)

var _only := ""
var _spawned: Array[Node] = []
var _sim_before := false


func _ready() -> void:
	suite_tag = "menacer"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[menacer] TIMED OUT")
		get_tree().quit(1))
	get_tree().current_scene = self
	_sim_before = AppPrefs.power_simulation
	AppPrefs.power_simulation = false
	for group: String in ["port", "pair", "gate", "buttons", "parts", "bay", "save", "spawn"]:
		if _only.is_empty() or _only == group:
			await call("_group_" + group)
			await _clear()
	AppPrefs.power_simulation = _sim_before
	_finish()


func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _clear() -> void:
	for n in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	_spawned.clear()
	for n: Node in get_children():
		n.queue_free()
	await _wait(3)


func _console() -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "genesis"
	sys.position = Vector3(0, 1, 0)
	sys.freeze = true
	add_child(sys)
	_spawned.append(sys)
	await _wait(20)
	sys.controller_ports().controller_info = GPGX_PORTS.duplicate(true)
	return sys


func _make(scene: PackedScene, at: Vector3, basis := Basis.IDENTITY) -> Node3D:
	var obj := scene.instantiate() as Node3D
	obj.position = at
	obj.basis = basis
	if obj is RigidBody3D:
		(obj as RigidBody3D).freeze = true
	add_child(obj)
	_spawned.append(obj)
	return obj


func _receiver(scene := RX_SCENE, at := RX_AT) -> IrGunReceiver:
	var rx := _make(scene, at, Basis(Vector3.UP, PI)) as IrGunReceiver
	await _wait(3)
	return rx


func _seat(sys: RetroSystem, rx: IrGunReceiver, socket: int) -> void:
	sys.restore_controller_plug(socket, rx.get_plug())
	await _wait(4)


func _gun() -> Menacer:
	var gun := _make(GUN_SCENE, GUN_AT) as Menacer
	await _wait(3)
	return gun


func _settle() -> void:
	await _wait(Menacer.LOOK_TICKS + 3)


func _ids(sys: RetroSystem) -> Array:
	var out: Array = [-1, -1]
	for e: Dictionary in sys.controller_ports().controller_info:
		var p := int(e.get("port", -1))
		if p >= 0 and p < out.size():
			out[p] = int(e.get("current_id", -1))
	return out


func _fire_sent(gun: Menacer) -> bool:
	return bool(gun.sent.get(ControllerBindings.LIGHTGUN_TRIGGER, false))


# ── port ──────────────────────────────────────────────────────────────────────

func _group_port() -> void:
	var sys := await _console()
	var rx := await _receiver()
	var plug := rx.get_plug()
	_ok(plug != null, "port/the receiver has a cord with a plug")
	if plug == null:
		return
	_ok(rx is MenacerReceiver, "port/it is the Menacer's receiver")
	var zones: Array = sys.controller_ports().zones
	_ok((zones[1] as XRToolsSnapZone).snap_filter.call(plug), "port/the plug fits socket 2")
	_ok((zones[0] as XRToolsSnapZone).snap_filter.call(plug), "port/and socket 1, as a Genesis plug does")
	await _seat(sys, rx, 1)
	_eq(rx.get_port_index(), 1, "port/seated in socket 2 it is on libretro port 1")
	_eq(_ids(sys)[1], MENACER, "port/and Genesis Plus GX is told its MD Menacer (516)")
	_ok(rx.port_reads_scope(), "port/the receiver knows it is read there")
	(zones[1] as XRToolsSnapZone).drop_object()
	await _wait(3)
	_ok(not rx.is_plugged_in(), "port/pulled, it is in no console")
	await _seat(sys, rx, 0)
	_eq(_ids(sys)[0], NONE, "port/in socket 1, where no Menacer is listed, the port is told nothing")
	_ok(not rx.port_reads_scope(), "port/and the receiver knows nobody reads it")


# ── pair ──────────────────────────────────────────────────────────────────────

func _group_pair() -> void:
	var sys := await _console()
	var ss_rx := await _receiver(SS_RX_SCENE, RX_AT + Vector3(0.3, 0, 0))
	await _seat(sys, ss_rx, 1)
	var gun := await _gun()
	await _wait(3)
	gun.call("_repair")
	_ok(gun.receiver() == null, "pair/a Super Scope's receiver is not the Menacer's to pair with")
	_ok(not (rx_is_scope_class()), "pair/the Menacer's receiver is no SuperScopeReceiver (a mod dressing that would dress it too)")
	(sys.controller_ports().zones[1] as XRToolsSnapZone).drop_object()
	await _wait(3)
	var rx := await _receiver()
	await _seat(sys, rx, 1)
	_ok(gun.receiver() == rx and rx.scope == gun, "pair/its own receiver seated, the gun pairs with it")
	_eq(gun.get_port_index(), 1, "pair/and drives its port")
	_ok(gun.get_connected_system() == null, "pair/the port is the receiver's to save, not the gun's")
	var scope := _make(SS_SCENE, GUN_AT + Vector3(0.5, 0, 0)) as SuperScope
	await _wait(3)
	scope.call("_repair")
	_ok(scope.receiver() == null and rx.scope == gun, "pair/and a Super Scope never pairs with the Menacer's receiver")
	(sys.controller_ports().zones[1] as XRToolsSnapZone).drop_object()
	await _wait(4)
	_ok(gun.receiver() == null and gun.get_port_index() == -1, "pair/the receiver pulled, the gun lets go")


func rx_is_scope_class() -> bool:
	var rx := RX_SCENE.instantiate()
	var is_scope := rx is SuperScopeReceiver
	rx.free()
	return is_scope


# ── gate ──────────────────────────────────────────────────────────────────────

func _group_gate() -> void:
	var sys := await _console()
	var rx := await _receiver()
	var gun := await _gun()
	await _seat(sys, rx, 1)
	gun.set_external_button(ControllerBindings.LIGHTGUN_TRIGGER, true)
	await _settle()
	_ok(gun.link_up(), "gate/2 m in front of the receiver, the link is up")
	_ok(_fire_sent(gun), "gate/and the trigger gets through")
	var lib := sys.get_libretro_node()
	gun._set_aim(lib, 1000, 2000, false)
	_ok(not gun.sent_offscreen, "gate/and the aim")

	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 0.6, 0.05)
	shape.shape = box
	wall.add_child(shape)
	add_child(wall)
	_spawned.append(wall)
	wall.global_position = Vector3(RX_AT.x, RX_AT.y, 1.0)
	await _settle()
	_ok(not gun.link_up() and not _fire_sent(gun), "gate/a wall between them cuts it")
	gun._set_aim(lib, 1000, 2000, false)
	_ok(gun.sent_offscreen, "gate/and the gun is off the screen")
	wall.global_position = Vector3(5, 1, 1)
	await _settle()
	_ok(gun.link_up(), "gate/taken away, the link is back")

	gun.global_basis = Basis(Vector3.UP, PI * 0.5)
	await _settle()
	_ok(not gun.link_up(), "gate/turned 90 degrees away, out of the beam")
	gun.global_basis = Basis.IDENTITY
	gun.global_position = Vector3(RX_AT.x, GUN_AT.y, Menacer.RANGE_MAX + 0.5)
	await _settle()
	_ok(not gun.link_up(), "gate/past its range, nothing")
	gun.global_position = Vector3(RX_AT.x, RX_AT.y, -2.0)
	gun.global_basis = Basis(Vector3.UP, PI)
	await _settle()
	_ok(not gun.link_up(), "gate/behind the receiver, its window cannot see the gun")
	gun.global_basis = Basis.IDENTITY
	gun.global_position = GUN_AT
	await _settle()
	_ok(gun.link_up(), "gate/in front again, up")
	gun.set_external_button(ControllerBindings.LIGHTGUN_TRIGGER, false)

	# Asleep: 30 s with nothing pressed (driven straight, not waited for).
	gun._track_idle(Menacer.SLEEP_SECONDS - 1.0, false)
	_ok(not gun.is_asleep(), "gate/29 s unused, still awake")
	gun._track_idle(2.0, false)
	await _settle()
	_ok(gun.is_asleep() and not gun.link_up(), "gate/30 s unused, it switches itself off and the link is down")
	gun._track_idle(0.016, true)
	await _settle()
	_ok(not gun.is_asleep() and gun.link_up(), "gate/a press wakes it")


# ── buttons ───────────────────────────────────────────────────────────────────

func _group_buttons() -> void:
	var gun := await _gun()
	var by: Dictionary = {}
	for e: Dictionary in gun._anim_btns:
		by[str((e["node"] as Node).name)] = e
	_eq(int(by.get("ButtonB", {}).get("lid", -1)), ControllerBindings.LIGHTGUN_AUX_A, "buttons/the top button is AUX_A (the core's B)")
	_eq(int(by.get("ButtonC", {}).get("lid", -1)), ControllerBindings.LIGHTGUN_AUX_B, "buttons/the middle one AUX_B (C)")
	_eq(int(by.get("ButtonStart", {}).get("lid", -1)), ControllerBindings.LIGHTGUN_START, "buttons/the bottom one START (pause)")
	var dir: Vector3 = by.get("ButtonB", {}).get("dir", Vector3.DOWN)
	_ok(dir.y > 0.5 and dir.z > 0.5, "buttons/pressed square to the front grip's face, back and up")
	var b := gun.get_node_or_null("ButtonB") as Node3D
	var s := gun.get_node_or_null("ButtonStart") as Node3D
	_ok(b != null and s != null and b.position.y > s.position.y and b.position.z < s.position.z,
		"buttons/top button above and ahead of the bottom one")
	_ok(gun.get_node_or_null("TriggerPivot") != null, "buttons/the trigger turns on its pin")
	_ok(b != null and b.position.z < -0.08, "buttons/on the FRONT grip, ahead of the trigger")


# ── parts ─────────────────────────────────────────────────────────────────────

func _group_parts() -> void:
	var gun := await _gun()
	_ok(gun.has_stock and gun.has_sight, "parts/a plain gun comes with its stock and sight")
	_ok(gun.stock_nodes.size() > 0 and gun.stock_nodes[0].visible, "parts/the stock shows")
	gun.set_parts(false, true)
	_ok(not gun.stock_nodes[0].visible and gun.sight_nodes[0].visible, "parts/stock off, sight on")
	gun.set_parts(false, false)
	_ok(not gun.sight_nodes[0].visible, "parts/pistol alone")
	var col := gun.get_node("CollisionShape3D") as CollisionShape3D
	var short_z := (col.shape as BoxShape3D).size.z
	gun.set_parts(true, false)
	_ok((col.shape as BoxShape3D).size.z > short_z + 0.2, "parts/the stock on makes the gun 20 cm longer to hold")
	for v: String in Menacer.PARTS_VARIANTS:
		var g := GUN_SCENE.instantiate() as Menacer
		g.model_variant = v
		g.position = GUN_AT + Vector3(1, 0, 0)
		g.freeze = true
		add_child(g)
		_spawned.append(g)
		await _wait(2)
		var want: Array = Menacer.PARTS_VARIANTS[v]
		_ok(g.has_stock == want[0] and g.has_sight == want[1], "parts/the variant '%s' comes so" % v)
	_eq(Menacer.VARIANT_ROWS.size(), 4, "parts/four ways to play")


# ── bay ───────────────────────────────────────────────────────────────────────

func _group_bay() -> void:
	var gun := await _gun()
	var bay := CellSlots.of(gun)
	_eq(bay.seats().size() if bay != null else 0, 6, "bay/six cells")
	_eq(CellSlots.size_of_seat(bay.seats()[0]) if bay != null and not bay.seats().is_empty() else "",
		"AAA", "bay/AAA cells")
	var supply := PowerInput.of(gun)
	_ok(supply != null and not bool(supply.own_supply()["supplied"]), "bay/with none in, its own supply is dead")


# ── save ──────────────────────────────────────────────────────────────────────

func _group_save() -> void:
	var sys := await _console()
	var rx := await _receiver()
	var gun := await _gun()
	await _seat(sys, rx, 1)
	gun.set_parts(true, false)
	var sp := ScenePersistence.new()
	var ids := {sys: 7, gun: 1, rx: 2}
	var grec: Dictionary = sp.serialize_node(gun, 1, ids)
	var rrec: Dictionary = sp.serialize_node(rx, 2, ids)
	_eq(str(grec.get("type", "")), "menacer", "save/the gun has an entry of its own")
	_ok(bool(grec.get("menacer_stock", false)) and not bool(grec.get("menacer_sight", true)), "save/with its stock on and its sight off")
	_ok(not grec.has("port_index"), "save/and no port: that is the receiver's")
	_eq(str(rrec.get("type", "")), "menacer_receiver", "save/the receiver has an entry")
	_ok(rrec.get("system") == 7 and int(rrec.get("port_index", -1)) == 1, "save/naming its console and socket 2")
	var room: Array = [grec, rrec, sp.serialize_node(sys, 7, ids)]
	_eq(ScenePersistence._objects_validation_error(room), "", "save/and the room's entries validate")
	(sys.controller_ports().zones[1] as XRToolsSnapZone).drop_object()
	await _wait(3)
	var back_gun := sp.deserialize_object(grec) as Menacer
	var back_rx := sp.deserialize_object(rrec) as MenacerReceiver
	_ok(back_gun != null and back_rx != null, "save/both are rebuilt")
	if back_gun == null or back_rx == null:
		return
	_ok(back_gun.has_stock and not back_gun.has_sight, "save/its parts set before it is in the room")
	for n: Node in [back_gun, back_rx]:
		n.set_meta(CoverSlots.RESTORING, true)
		add_child(n)
		_spawned.append(n)
	gun.queue_free()
	rx.queue_free()
	await _wait(4)
	_ok(back_gun.has_stock and not back_gun.has_sight, "save/a variant does not undo a save's parts")
	sp._restore_menacer(self, 1, back_gun, {}, grec)
	sp._restore_super_scope_receiver(self, 2, back_rx, {7: sys}, rrec)
	await _wait(6)
	_ok(back_rx.is_plugged_in() and back_rx.get_port_index() == 1, "save/the receiver back in socket 2")
	_ok(back_gun.receiver() == back_rx, "save/and the gun pairs with it")


# ── spawn ─────────────────────────────────────────────────────────────────────

func _group_spawn() -> void:
	var tokens: Array = []
	for item: Dictionary in SpawnCatalog.items_for("genesis"):
		tokens.append(str(item.get("spawn", "")))
	for token: String in ["menacer", "menacer_receiver", "battery_aaa", "light_gun"]:
		_ok(tokens.has(token), "spawn/the Genesis card offers %s" % token)
	var gun := ScenePersistence.instantiate("menacer")
	_ok(gun is Menacer, "spawn/menacer builds the gun")
	var rx := ScenePersistence.instantiate("menacer_receiver")
	_ok(rx is MenacerReceiver, "spawn/menacer_receiver builds the receiver")
	for n: Node in [gun, rx]:
		if n != null:
			n.free()
