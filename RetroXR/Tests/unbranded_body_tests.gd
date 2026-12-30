## The Atari 2600, the Genesis, the Dreamcast, their pads and cartridge, the N64 pad and the SNES
## Mouse, on RetroXR's own unbranded shells: every key, switch, lamp, door, lid, socket and seat is
## where the shell has it and moves the way it should. nes_ps1_body_tests' helpers.
##   godot --headless --path RetroXR res://Tests/unbranded_body_tests.tscn [-- --only=atari|genesis|dreamcast|pads|mouse|cart]
extends "res://Tests/nes_ps1_body_tests.gd"

const CX40 := "res://Scenes/Objects/controllers/atari/atari_2600_cx40.tscn"
const CX30 := "res://Scenes/Objects/controllers/atari/atari_2600_cx30.tscn"
const N64_PAD := "res://Scenes/Objects/controllers/n64/n64_controller.tscn"
const SNES_MOUSE := "res://Scenes/Objects/peripherals/snes_mouse.tscn"


func _ready() -> void:
	suite_tag = "bodies"
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		push_error("[bodies] TIMEOUT")
		get_tree().quit(1))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
	if _only in ["", "atari"]:
		await _atari()
	if _only in ["", "genesis"]:
		await _genesis()
	if _only in ["", "dreamcast"]:
		await _dreamcast()
	if _only in ["", "pads"]:
		await _loose_pads()
	if _only in ["", "mouse"]:
		await _mouse()
	if _only in ["", "cart"]:
		await _cart_label()
	_finish()


func _dir(sys: Node3D, world: Vector3) -> Vector3:
	return (sys.global_basis.inverse() * world).normalized()


## Every A/V socket stands on `jack` (the first one, for a row of them) and opens out of the back.
func _av_sockets(sys: RetroSystem, count: int, jack: Vector3, tol_mm: float, what: String) -> void:
	var ports: Array[Node3D] = []
	for n: Node3D in sys.find_children("*", "Node3D", true, false):
		if n is RcaPort or n is MultiAvPort:
			ports.append(n)
	_eq(ports.size(), count, what + "/its A/V sockets")
	var nearest := INF
	for port in ports:
		nearest = minf(nearest, sys.to_local(port.global_position).distance_to(jack))
		_ok(_dir(sys, port.global_basis.z).dot(Vector3.FORWARD) > 0.999, what + "/an A/V socket opens out of the back")
	_ok(nearest * 1000.0 <= tol_mm, what + "/and stands where the shell has it", "%.1f mm off" % (nearest * 1000.0))


# --- the Atari 2600 -------------------------------------------------------------

func _atari() -> void:
	var sys := await _machine("atari2600")
	var model := sys.get_model() as RetroSystemModelAtari2600
	_ok(model != null, "atari/the row wears the 2600")
	if model == null:
		return
	var part := func(n: String) -> Node3D: return model.find_child(n, true, false) as Node3D
	var at := func(n: String) -> Vector3: return sys.to_local((part.call(n) as Node3D).global_position)
	var up_panel := Vector3(0.0, 0.6432, -0.7657)
	_boxes_stand_on_the_floor(sys, 0.0876, "atari/case")

	# POWER latches up the panel, RESET is pushed down it and springs home.
	var power := part.call("PowerSwitch") as VRSlider
	var lever := part.call("Switch_Power") as Node3D
	var rest := sys.to_local(lever.global_position)
	power.set_value_no_signal(1.0)
	await _secs(0.3)
	var went := sys.to_local(lever.global_position) - rest
	_ok(went.normalized().dot(up_panel) > 0.999 and absf(went.length() - 0.006) < 0.0003, "atari/POWER slides up the panel", "%.2v mm" % (went * 1000.0))
	power.set_value_no_signal(0.0)
	await _secs(0.3)
	_near(sys.to_local(lever.global_position), rest, 0.1, "atari/and down again")
	var reset := part.call("ResetSwitch") as VRSpringReturnSlider
	var blade := part.call("Switch_GameReset") as Node3D
	rest = sys.to_local(blade.global_position)
	PokeWake.wake(reset)  # a hand that pushed it has it awake
	reset.set_value_no_signal(1.0)
	went = sys.to_local(blade.global_position) - rest
	_ok(went.normalized().dot(-up_panel) > 0.999 and went.length() > 0.005, "atari/GAME RESET slides down the panel", "%.2v mm" % (went * 1000.0))
	await _secs(0.5)
	_near(sys.to_local(blade.global_position), rest, 0.1, "atari/and springs home by itself")
	for pair: Array in [[power, lever], [reset, blade]]:
		var col := (pair[0] as Node3D).find_children("*", "CollisionShape3D", false, false)[0] as CollisionShape3D
		var cap := pair[1] as MeshInstance3D
		var box := AABB(-(col.shape as BoxShape3D).size * 0.5, (col.shape as BoxShape3D).size)
		_ok(box.has_point(col.global_transform.affine_inverse() * (cap.global_transform * cap.get_aabb().get_center())),
			"atari/%s: its touch box is round its lever" % cap.name)

	for i in 2:
		_ok(_zone_at(sys, at.call("Port%dAnchor" % (i + 1))), "atari/socket %d is on the shell's" % (i + 1))
	_av_sockets(sys, 3, Vector3(0.1355, 0.036, -0.1159 - 0.01002), 0.2, "atari")
	var case_box := _bounds(sys, model)
	for port: RcaPort in sys.find_children("*", "RcaPort", true, false):
		var p := sys.to_local(port.global_position)
		_ok(p.y > 0.0 and p.y < 0.0876 and absf(p.x) < case_box.end.x and absf(p.z - case_box.position.z) < 0.012, "atari/a phono socket is on the rear wall", "%.1v mm" % (p * 1000.0))

	# The cartridge: square to the panel, its connector 42 mm down the slot, its art to the front.
	var cart := await _loose(CART_SCENE, {"systemid": "atari2600", "game_label": "Combat"})
	(sys.get_node("CartridgeSlot") as XRToolsSnapZone).pick_up_object(cart)
	await _secs(0.5)
	var out := Vector3(0.0, 0.7657, 0.6432)
	_ok(_dir(sys, cart.global_basis.y).dot(out) > 0.999, "atari/a cartridge stands square to the panel")
	var foot := sys.to_local(cart.to_global(Vector3(0, -MediaDimensions.cart_size("atari2600").y * 0.5, 0)))
	_near(foot, (at.call("SlotMouth") as Vector3) - out * 0.0422, 0.3, "atari/its connector is 42 mm down the slot's mouth")
	_ok(_dir(sys, cart.global_basis.z).dot(Vector3.BACK) < -0.7, "atari/its main label faces the television")
	var title := cart.get_node_or_null("SpineTitle") as Label3D
	_ok(title != null and title.text == "Combat" and title.visible, "atari/the end label has the game's name")
	if title != null:
		_ok(_dir(sys, title.global_basis.z).dot(out) > 0.999, "atari/and faces out of the slot")
		_ok(_dir(sys, title.global_basis.x).dot(Vector3.RIGHT) > 0.999 and _dir(sys, title.global_basis.y).z < -0.7,
			"atari/and reads the right way up to the player in front", "x %s up %s" % [_dir(sys, title.global_basis.x), _dir(sys, title.global_basis.y)])
	await _plug_goes_in(sys, CX40, Vector3.FORWARD, 0.005, "atari")
	sys.queue_free()
	cart.queue_free()
	await _frames(4)


## A pad's plug in the console's first socket, on the side of the case `out` points from.
func _plug_goes_in(sys: RetroSystem, pad_path: String, out: Vector3, at_least: float, what: String) -> void:
	var pad := await _loose(load(pad_path))
	var plug := pad.call("get_plug") as RigidBody3D
	sys.restore_controller_plug(0, plug)
	await _secs(0.4)
	var mouth := NAN
	for z: Node3D in sys.find_children("*", "XRToolsSnapZone", true, false):
		if (z as XRToolsSnapZone).picked_up_object == plug:
			mouth = sys.to_local(z.global_position).dot(out)
	var far := -INF
	var near := INF
	for mi: MeshInstance3D in plug.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh != null and mi.is_visible_in_tree():
			var box := (sys.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
			for i in 8:
				far = maxf(far, box.get_endpoint(i).dot(out))
				near = minf(near, box.get_endpoint(i).dot(out))
	_ok(is_finite(mouth) and mouth - near > at_least, what + "/a pad's plug goes into its socket", "%.1f mm in" % ((mouth - near) * 1000.0))
	_ok(far - mouth > 0.02, what + "/and its body stays outside", "%.1f mm out" % ((far - mouth) * 1000.0))
	pad.queue_free()
	await _frames(4)


# --- the Genesis ----------------------------------------------------------------

func _genesis() -> void:
	var sys := await _machine("genesis")
	var model := sys.get_model() as RetroSystemModelGenesis
	_ok(model != null, "genesis/the row wears the Model 2")
	if model == null:
		return
	var part := func(n: String) -> Node3D: return model.find_child(n, true, false) as Node3D
	var at := func(n: String) -> Vector3: return sys.to_local((part.call(n) as Node3D).global_position)
	await _key(sys, "PowerButton", part.call("ButtonPower"), Vector3.DOWN, "genesis/POWER")
	await _key(sys, "ResetButton", part.call("ButtonReset"), Vector3.DOWN, "genesis/RESET")
	_boxes_stand_on_the_floor(sys, 0.048, "genesis/case")
	for i in 2:
		_ok(_zone_at(sys, (at.call("Port%dAnchor" % (i + 1)) as Vector3) - Vector3(0, 0, 0.0055)), "genesis/socket %d is on the shell's" % (i + 1))
	_av_sockets(sys, 1, (at.call("AvOutAnchor") as Vector3) - Vector3(0, 0, 0.0005), 0.2, "genesis")

	# The doors fall flat for a cartridge, each about its own outer edge, and shut after it.
	var front := part.call("SlotFlapFront") as MeshInstance3D
	var rear := part.call("SlotFlapRear") as MeshInstance3D
	var middle := func(m: MeshInstance3D) -> Vector3: return sys.to_local(m.to_global(m.get_aabb().get_center()))
	var front_at: Vector3 = middle.call(front)
	var rear_at: Vector3 = middle.call(rear)
	_ok(front_at.z > rear_at.z + 0.005, "genesis/two doors meet over the slot")
	var cart := await _loose(CART_SCENE, {"systemid": "genesis"})
	(sys.get_node("CartridgeSlot") as XRToolsSnapZone).pick_up_object(cart)
	await _secs(0.6)
	var size := MediaDimensions.cart_size("genesis")
	var laid := (sys.global_transform.affine_inverse() * cart.global_transform) * AABB(-size * 0.5, size)
	_ok(absf(laid.position.y - 0.0375) < 0.0003 and absf(laid.get_center().z - (at.call("CartAnchor") as Vector3).z) < 0.0003,
		"genesis/a cartridge's edge is in the connector, on the shell's seat", "%s" % laid)
	for row: Array in [[front, front_at, 1.0], [rear, rear_at, -1.0]]:
		var now: Vector3 = middle.call(row[0])
		_ok(now.y < (row[1] as Vector3).y - 0.003 and (now.z - (row[1] as Vector3).z) * float(row[2]) > 0.002,
			"genesis/%s falls in and out of the cartridge's way" % (row[0] as Node).name, "%.1v mm" % ((now - (row[1] as Vector3)) * 1000.0))
	var gap: float = (middle.call(front) as Vector3).z - (middle.call(rear) as Vector3).z
	_ok(gap > size.z, "genesis/the doors stand clear of a %.0f mm cartridge" % (size.z * 1000.0), "%.1f mm" % (gap * 1000.0))
	(sys.get_node("CartridgeSlot") as XRToolsSnapZone).drop_object()
	await _secs(0.5)
	_near(middle.call(front), front_at, 0.1, "genesis/taken out, the doors shut")

	for n: String in ["ExpansionLid", "EdgeCover"]:
		_ok((part.call(n) as Node3D).visible, "genesis/%s is on a bare console" % n)
	model.on_units_changed(["sega_cd"])
	for n: String in ["ExpansionLid", "EdgeCover"]:
		_ok(not (part.call(n) as Node3D).visible, "genesis/%s comes off for a Sega CD" % n)
	model.on_units_changed([])
	_ok((part.call("EdgeCover") as Node3D).visible, "genesis/and goes back on")
	_lamp(model, part.call("PowerLight"), "genesis")
	sys.queue_free()
	cart.queue_free()
	await _frames(4)


func _lamp(model: RetroSystemModel, lens: MeshInstance3D, what: String) -> void:
	model.on_power_on()
	var mat := lens.get_active_material(0) as BaseMaterial3D
	_ok(mat != null and mat.emission_energy_multiplier > 0.5 and mat.emission.r > mat.emission.b * 2.0, what + "/switched on, the lamp is lit")
	model.on_power_off()
	_ok(mat != null and mat.emission_energy_multiplier == 0.0, what + "/switched off, it is dark")


# --- the Dreamcast --------------------------------------------------------------

func _dreamcast() -> void:
	var sys := await _machine("dreamcast")
	var model := sys.get_model() as RetroSystemModelDreamcast
	_ok(model != null, "dreamcast/the row wears the Dreamcast")
	if model == null:
		return
	var shell := model.get_node("Shell")
	var part := func(n: String) -> Node3D: return shell.find_child(n, true, false) as Node3D
	var at := func(n: String) -> Vector3: return sys.to_local((part.call(n) as Node3D).global_position)
	await _key(sys, "PowerButton", part.call("PowerButton"), Vector3.DOWN, "dreamcast/POWER")
	await _key(sys, "EjectButton", part.call("OpenButton"), Vector3.DOWN, "dreamcast/OPEN")
	_boxes_stand_on_the_floor(sys, 0.075, "dreamcast/case")
	var case_box := _bounds(sys, shell)
	_ok(absf(case_box.position.y) < 0.0005, "dreamcast/the shell stands on its feet", "%.1f mm" % (case_box.position.y * 1000.0))
	for i in 4:
		var hole: Vector3 = at.call("Port%sAnchor" % "ABCD"[i])
		var seat: Vector3 = at.call("ControllerPort%d" % (i + 1))
		_ok(_zone_at(sys, seat) and Vector2(seat.x - hole.x, seat.y - hole.y).length() < 0.0001 and seat.z > hole.z and seat.z < case_box.end.z + 0.001,
			"dreamcast/socket %d is on the shell's, at the panel's face" % (i + 1), "%.1v mm, its floor %.1v" % [seat * 1000.0, hole * 1000.0])
	_av_sockets(sys, 1, at.call("AvOut"), 0.2, "dreamcast")

	# The bay: a fresh console's modem fills the opening, inside the case's own bounds.
	var modem := (sys.expansion_hardware().unit_socket("dreamcast_bay") as XRToolsSnapZone).picked_up_object as RetroExpansion
	_ok(modem != null and modem.expansion_id == "dreamcast_modem", "dreamcast/it comes with the modem in its bay")
	if modem != null:
		var unit := _bounds(sys, modem)
		_ok(case_box.grow(0.002).encloses(unit) and absf(unit.end.x - case_box.end.x) < 0.002, "dreamcast/which fills the case's right side", "%s in %s" % [unit, case_box])

	# The lid, its boxes, and the disc on its bed.
	var lid := part.call("Lid") as Node3D
	var edge := func() -> Vector3:
		var m := (lid if lid is MeshInstance3D else lid.find_children("*", "MeshInstance3D", true, false)[0]) as MeshInstance3D
		return sys.to_local(m.global_transform * Vector3(0, 0, m.get_aabb().end.z))
	var shut: Vector3 = edge.call()
	var cover := sys.get_node_or_null("LidPlate") as CollisionShape3D
	var pointer := sys.get_node_or_null("PointerArea/LidCrown") as CollisionShape3D
	_ok(cover != null and pointer != null and not cover.disabled and not pointer.disabled, "dreamcast/shut, the lid is solid")
	model.play_open()
	await _secs(0.7)
	_ok(absf(model.get_lid_angle_deg() - 70.0) < 0.5, "dreamcast/OPEN springs the lid up", "%.1f deg" % model.get_lid_angle_deg())
	_ok((edge.call() as Vector3).y > shut.y + 0.08, "dreamcast/its front edge goes UP")
	_ok(cover != null and cover.disabled and pointer.disabled, "dreamcast/and a pointer reaches the disc well")
	var disc := await _loose(DISC_SCENE, {"systemid": "dreamcast"})
	(sys.get_node("CartridgeSlot") as XRToolsSnapZone).pick_up_object(disc)
	await _secs(0.5)
	_near(sys.to_local(disc.global_position), at.call("DiscSeat"), 0.3, "dreamcast/a disc lies on the bed")
	_ok(_dir(sys, disc.global_basis.y).dot(Vector3.UP) > 0.9999, "dreamcast/level")
	model.play_close()
	await _secs(0.6)
	_ok(model.get_lid_angle_deg() < 0.5 and not cover.disabled, "dreamcast/pushed shut, it is solid again")
	_lamp(model, part.call("PowerLED"), "dreamcast")
	sys.queue_free()
	disc.queue_free()
	await _frames(4)


# --- the pads -------------------------------------------------------------------

func _loose_pads() -> void:
	var into_back := Vector3(0.0, -0.032, 0.915).normalized()
	for row: Array in [
		["cx40", CX40, {0: ["Button", Vector3.DOWN]}],
		["cx30", CX30, {0: ["Button", Vector3.RIGHT]}],
		["n64", N64_PAD, {0: ["Btn_A", Vector3.DOWN], 1: ["Btn_B", Vector3.DOWN], 3: ["Btn_Start", Vector3.DOWN], 8: ["Btn_C_Down", Vector3.DOWN],
			9: ["Btn_C_Up", Vector3.DOWN], 10: ["Btn_L", into_back], 11: ["Btn_R", into_back], 12: ["Btn_Z", Vector3(0.0, 0.829, 0.559)]}],
	]:
		var pad := await _loose(load(row[1])) as AnimatedController
		var tag := "pads/%s: " % row[0]
		var shell := _bounds(pad, pad.get_node("Model") as Node3D)
		var col := pad.get_node("CollisionShape3D") as CollisionShape3D
		var box := AABB(col.position - (col.shape as BoxShape3D).size * 0.5, (col.shape as BoxShape3D).size)
		_ok(absf(shell.position.y - box.position.y) < 0.003, tag + "it stands on its shell's own underside", "shell %.1f mm, box %.1f" % [shell.position.y * 1000.0, box.position.y * 1000.0])
		# A cord's sleeve sticks out of the far end, so that end is only held inside the shell.
		_ok(absf(shell.size.x - box.size.x) < 0.012 and absf(shell.end.z - box.end.z) < 0.003 and box.position.z > shell.position.z - 0.003,
			tag + "its box is its shell's", "shell %s, box %s" % [shell, box])
		var cord := pad.get_node("CableAttachPoint") as Node3D
		_ok(shell.grow(0.002).has_point(pad.to_local(cord.global_position)), tag + "its cord leaves the shell itself", "%.1v mm in %s" % [cord.position * 1000.0, shell])
		var table: Dictionary = row[2]
		for bit: int in table:
			var before := _poses(pad)
			pad.set_external_buttons(&"test", 1 << bit)
			await _secs(0.25)
			var moved: Array[String] = []
			var went := Vector3.ZERO
			for mi: MeshInstance3D in before:
				var c := mi.get_aabb().get_center()
				var d := mi.to_global(c) - (mi.get_parent() as Node3D).to_global((before[mi] as Transform3D) * c)
				if d.length() > 0.0002:
					moved.append(String(mi.name))
					went = pad.global_basis.inverse() * d
			_ok(moved.size() == 1 and moved[0] == table[bit][0], tag + "button %d moves %s alone" % [bit, table[bit][0]], "%s" % [moved])
			_ok(went.normalized().dot(table[bit][1]) > 0.85 and went.length() < 0.004, tag + "button %d goes into the shell" % bit, "%.2v mm" % (went * 1000.0))
			pad.set_external_buttons(&"test", 0)
			await _secs(0.25)
			var back := true
			for mi: MeshInstance3D in before:
				back = back and mi.transform.origin.distance_to((before[mi] as Transform3D).origin) < 0.0002
			_ok(back, tag + "button %d comes back" % bit)
		pad.queue_free()
		await _frames(3)


# --- the SNES Mouse ---------------------------------------------------------------

func _mouse() -> void:
	var mouse := await _loose(load(SNES_MOUSE)) as SnesMouse
	var model := mouse.get_node("MouseVisual/Model") as Node3D
	var shell := _bounds(mouse, model)
	var col := mouse.get_node("CollisionShape3D") as CollisionShape3D
	var box := AABB(col.position - (col.shape as BoxShape3D).size * 0.5, (col.shape as BoxShape3D).size)
	_ok(absf(shell.position.y) < 0.0001, "mouse/its feet are on the desk", "%.2f mm" % (shell.position.y * 1000.0))
	_ok((shell.position - box.position).length() < 0.0007 and (shell.end - box.end).length() < 0.0007, "mouse/its box is its shell's", "shell %s, box %s" % [shell, box])
	var cord := model.find_child("CordExit", true, false) as Node3D
	var attach := mouse.get_node("MouseVisual/CableAttachPoint") as Node3D
	_ok(cord != null and mouse.to_local(cord.global_position).distance_to(mouse.to_local(attach.global_position)) < 0.0003,
		"mouse/its cord leaves the shell's own collar", "%.2v mm" % (mouse.to_local(attach.global_position) * 1000.0))
	var plug := mouse.cable_instance().get_node("ControllerPlug") as Node3D
	_ok(plug.find_child("CordExit", true, false) != null, "mouse/its plug wears the shell's own SNES plug")

	# Each key rocks about its rear edge: the front goes down, the rear stays.
	_eq(mouse._anim_btns.size(), 2, "mouse/two keys")
	for e: Dictionary in mouse._anim_btns:
		var key := e["node"] as MeshInstance3D
		var b := key.get_aabb()
		var tip := Vector3(b.get_center().x, b.get_center().y, b.position.z)
		var heel := Vector3(b.get_center().x, b.end.y, b.end.z)
		var rest: Transform3D = e["rest"]
		var pressed: Transform3D = mouse._button_pose(e, 1.0)
		var tip_went := pressed * tip - rest * tip
		_ok(tip_went.y < -0.0004 and tip_went.y > -0.0009, "mouse/%s: its front goes down, less than it stands proud" % key.name, "%.2v mm" % (tip_went * 1000.0))
		_near(pressed * heel, rest * heel, 0.02, "mouse/%s: about its rear edge" % key.name)
	var sides: Array[float] = []
	for e: Dictionary in mouse._anim_btns:
		var key := e["node"] as MeshInstance3D
		sides.append(mouse.to_local(key.to_global(key.get_aabb().get_center())).x * (1.0 if int(e["bit"]) == RetroMouse.MOUSE_BTN_RIGHT else -1.0))
	_ok(sides.size() == 2 and sides[0] > 0.003 and sides[1] > 0.003, "mouse/the left key is on the left", "%s" % [sides])
	mouse.queue_free()
	await _frames(3)


# --- the 2600's cartridge, in the menu --------------------------------------------

func _cart_label() -> void:
	var cart := await _loose(CART_SCENE, {"systemid": "atari2600", "game_label": "Pitfall!"}) as RetroCartridge
	var nes := await _loose(CART_SCENE, {"systemid": "nes"}) as RetroCartridge
	_eq(MenuThumbBaker.medium_kind(cart), MenuThumbBaker.CARTRIDGE_DOWN, "cart/the menu pictures a 2600 cartridge connector up")
	_eq(MenuThumbBaker.medium_kind(nes), "cartridge", "cart/and a NES one as it stands")
	_ok(MenuThumbBaker.VIEW_FROM.has(MenuThumbBaker.CARTRIDGE_DOWN) and MenuTileStage.FACING.has(MenuThumbBaker.CARTRIDGE_DOWN), "cart/both the picture and the live tile know how")
	var camera := Camera3D.new()
	add_child(camera)
	MenuThumbBaker.frame_camera(camera, cart, MenuThumbBaker.CARTRIDGE_DOWN)
	_ok(camera.global_basis.y.dot(-cart.global_basis.y) > 0.8 and camera.global_basis.z.dot(cart.global_basis.z) > 0.8, "cart/its picture has the label upright and facing")
	var main := cart.get_node_or_null("GameLabel") as Label3D
	if main == null:
		for l: Label3D in cart.find_children("*", "Label3D", true, false):
			if l.name != "SpineTitle" and l.visible:
				main = l
	_ok(main != null and main.global_basis.y.normalized().dot(-cart.global_basis.y) > 0.999, "cart/with no art, the title on it reads the same way")
	_ok(cart.get_node_or_null("SpineTitle") != null and nes.get_node_or_null("SpineTitle") == null, "cart/only it has a title on its end")
	for n: Node in [camera, cart, nes]:
		n.queue_free()
	await _frames(3)
