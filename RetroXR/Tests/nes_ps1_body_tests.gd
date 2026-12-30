## The NES, the PlayStation, their pads and their plugs, on RetroXR's own shells: every key,
## lamp, lid, flap, socket and seat is where the shell has it and moves the way it should.
##   godot --headless --path RetroXR res://Tests/nes_ps1_body_tests.tscn [-- --only=nes|psx|pads]
extends "res://Tests/test_suite.gd"

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const DISC_SCENE := preload("res://Scenes/Objects/media/disc.tscn")
const CARD_SCENE := preload("res://Scenes/Objects/media/memory_card.tscn")
const NES_PAD := "res://Scenes/Objects/controllers/nes/nes_controller.tscn"
const PS1_PAD := "res://Scenes/Objects/controllers/playstation/ps1_controller.tscn"
const PS1_DUALSHOCK := "res://Scenes/Objects/controllers/playstation/ps1_dualshock.tscn"

var _only := ""


func _ready() -> void:
	suite_tag = "nesps1"
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		push_error("[nesps1] TIMEOUT")
		get_tree().quit(1))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
	if _only in ["", "nes"]:
		await _nes()
	if _only in ["", "psx"]:
		await _psx()
	if _only in ["", "pads"]:
		await _pads()
	_finish()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _near(got: Vector3, want: Vector3, tol_mm: float, what: String) -> void:
	_ok(got.distance_to(want) * 1000.0 <= tol_mm, what, "at %.1v mm, want %.1v" % [got * 1000.0, want * 1000.0])


## A console, turned off the room's axes: a part placed in the ROOM's frame and not in the
## console's own is right only when it stands dead ahead.
func _machine(systemid: String) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = systemid
	sys.transform = Transform3D(Basis(Vector3.UP, 0.6), Vector3(0.4, 1, -0.3))
	sys.freeze = true
	add_child(sys)
	sys.add_to_group("spawned")
	await _frames(40)
	return sys


func _loose(scene: PackedScene, props := {}) -> RigidBody3D:
	var n := scene.instantiate() as RigidBody3D
	for key: String in props:
		n.set(key, props[key])
	n.freeze = true
	n.position = Vector3(0, 4, 0)
	add_child(n)
	n.add_to_group("spawned")
	await _frames(10)
	return n


## Whether one of the console's snap zones stands at `where`, in the console's frame.
func _zone_at(sys: RetroSystem, where: Vector3) -> bool:
	for z: Node3D in sys.find_children("*", "XRToolsSnapZone", true, false):
		if sys.to_local(z.global_position).distance_to(where) < 0.0001:
			return true
	return false


## A key goes into the case along `dir` and comes back.
func _key(sys: RetroSystem, button: String, cap: Node3D, dir: Vector3, what: String) -> void:
	var btn := sys.get_node(button) as VRButton
	_ok(cap != null and not (btn.get_node("ButtonMesh") as Node3D).visible, what + ": the shell's own cap is worn, not the cabinet's")
	if cap == null:
		return
	var mesh := cap as MeshInstance3D
	var at := mesh.global_transform.affine_inverse() * btn.global_position
	_ok(mesh.get_aabb().grow(0.001).has_point(at), what + ": the button is on its cap", "%.1v mm" % (at * 1000.0))
	var rest := sys.to_local(cap.global_position)
	btn.set_latched_pressed(true)
	await _secs(0.3)
	var went := sys.to_local(cap.global_position) - rest
	_ok(went.dot(dir) > 0.0006 and went.length() < 0.004 and went.normalized().dot(dir) > 0.99,
		what + ": pressed, it goes into the case", "%.2v mm" % (went * 1000.0))
	btn.set_latched_pressed(false)
	await _secs(0.3)
	_near(sys.to_local(cap.global_position), rest, 0.1, what + ": and comes back")


func _boxes_stand_on_the_floor(sys: RetroSystem, height: float, what: String) -> void:
	var low := INF
	var high := -INF
	for col: CollisionShape3D in sys.find_children("*", "CollisionShape3D", false, false):
		# The NES door's plates are PLUG_MARGIN larger than the door, to seal the bay.
		if col.disabled or not (col.shape is BoxShape3D) or String(col.name).begins_with("BayFlap"):
			continue
		var half := (col.shape as BoxShape3D).size.y * 0.5
		low = minf(low, col.position.y - half)
		high = maxf(high, col.position.y + half)
	_ok(absf(low) < 0.0005, what + ": it stands on its feet", "%.1f mm" % (low * 1000.0))
	_ok(absf(high - height) < 0.002, what + ": and is as high as its case", "%.1f mm" % (high * 1000.0))


# --- the NES --------------------------------------------------------------------

func _nes() -> void:
	var sys := await _machine("nes")
	var model := sys.get_model() as RetroSystemModelNES
	_ok(model != null, "nes/the row wears the NES")
	if model == null:
		return
	var part := func(n: String) -> Node3D: return model.find_child(n, true, false) as Node3D
	var at := func(n: String) -> Vector3: return sys.to_local((part.call(n) as Node3D).global_position)
	await _key(sys, "PowerButton", part.call("ButtonPower"), Vector3.FORWARD, "nes/POWER")
	await _key(sys, "ResetButton", part.call("ButtonReset"), Vector3.FORWARD, "nes/RESET")
	_boxes_stand_on_the_floor(sys, 0.088, "nes/case")

	for i in 2:
		_ok(_zone_at(sys, at.call("Port%dAnchor" % (i + 1))), "nes/socket %d is on the shell's" % (i + 1))
	for port: RcaPort in sys.find_children("*", "RcaPort", true, false):
		var out := sys.global_basis.inverse() * port.global_basis.z
		if port.rf_feed:
			_near(sys.to_local(port.global_position), at.call("RfAnchor"), 0.1, "nes/RF OUT is on its jack")
			_ok(out.dot(Vector3.FORWARD) > 0.999, "nes/and faces out of the back")
		else:
			var jack := "JackYellow" if port.channel == RcaPort.Channel.VIDEO else "JackRed"
			_near(sys.to_local(port.global_position), at.call(jack), 12.0, "nes/%s is on its jack" % jack)
			_ok(out.dot(Vector3.RIGHT) > 0.999, "nes/and faces out of the right side")

	var slide := model.find_child("ChannelSwitch", true, false) as VRSlider
	_ok(slide != null, "nes/CH3-CH4 is a switch")
	if slide != null:
		var knob := part.call("ChannelKnob") as Node3D
		var rest := sys.to_local(knob.global_position)
		_eq(model.get_rf_channel(), 3, "nes/it starts on channel 3")
		slide.set_value(1.0)
		await _frames(4)
		_near(sys.to_local(knob.global_position), rest - Vector3(RetroSystemModelNES.CH_THROW, 0, 0), 0.1, "nes/slid, the shell's knob goes across")
		_eq(model.get_rf_channel(), 4, "nes/and the console is on channel 4")

	# The cartridge: laid in at the carriage's slope, then pushed down onto the connector.
	model.set_lid_angle_deg(105.0)
	var cart := await _loose(CART_SCENE, {"systemid": "nes"})
	(sys.get_node("CartridgeSlot") as XRToolsSnapZone).pick_up_object(cart)
	await _secs(0.5)
	_ok(sys.to_local(cart.global_position).y > (at.call("CartAnchor") as Vector3).y + 0.004, "nes/a cartridge laid in rides high on the carriage")
	sys.toggle_cart_tray()
	await _secs(0.8)
	_near(sys.to_local(cart.global_position), at.call("CartAnchor"), 0.6, "nes/pushed down, it is on the shell's seat")
	var env := AABB(Vector3(-0.1284, 0, -0.1018), Vector3(0.2568, 0.088, 0.2036))
	var size := MediaDimensions.cart_size("nes")
	var laid := (sys.global_transform.affine_inverse() * cart.global_transform) * AABB(-size * 0.5, size)
	_ok(env.encloses(laid), "nes/and all of it is inside the case, so the door shuts", "%s" % laid)

	model.on_power_on()
	var lens := (part.call("PowerLight") as MeshInstance3D).get_active_material(0) as BaseMaterial3D
	_ok(lens.emission_energy_multiplier > 0.5, "nes/switched on, the lamp is lit")
	model.on_power_off()
	_ok(lens.emission_energy_multiplier == 0.0, "nes/switched off, it is dark")
	await _plug_seats(sys, NES_PAD, 0.012, "nes")
	sys.queue_free()
	cart.queue_free()
	await _frames(4)


# --- the PlayStation ------------------------------------------------------------

func _psx() -> void:
	var sys := await _machine("psx")
	var model := sys.get_model() as RetroSystemModelPlayStation
	_ok(model != null, "psx/the row wears the PlayStation")
	if model == null:
		return
	var part := func(n: String) -> Node3D: return model.find_child(n, true, false) as Node3D
	var at := func(n: String) -> Vector3: return sys.to_local((part.call(n) as Node3D).global_position)
	await _key(sys, "PowerButton", part.call("ButtonPower"), Vector3.DOWN, "psx/POWER")
	await _key(sys, "ResetButton", part.call("ButtonReset"), Vector3.DOWN, "psx/RESET")
	await _key(sys, "EjectButton", part.call("ButtonOpen"), Vector3.DOWN, "psx/OPEN")
	_boxes_stand_on_the_floor(sys, 0.0599, "psx/case")

	for i in 2:
		_ok(_zone_at(sys, at.call("ControllerPort%d" % (i + 1))), "psx/socket %d is on the shell's" % (i + 1))
	for port: RcaPort in sys.find_children("*", "RcaPort", true, false):
		var jack: String = {RcaPort.Channel.VIDEO: "VideoOutPort", RcaPort.Channel.AUDIO_L: "AudioOutLPort", RcaPort.Channel.AUDIO_R: "AudioOutRPort"}[port.channel]
		var off := sys.to_local(port.global_position) - (at.call(jack) as Vector3)
		_ok(Vector2(off.x, off.y).length() < 0.0001 and absf(off.z) < 0.004, "psx/%s is on its jack" % jack, "%.1v mm" % (off * 1000.0))
		_ok((sys.global_basis.inverse() * port.global_basis.z).dot(Vector3.FORWARD) > 0.999, "psx/and faces out of the back")

	# The lid, its boxes, and the disc under it.
	var lid := part.call("DiscLid") as MeshInstance3D
	var front := lid.global_transform * Vector3(0, 0, lid.get_aabb().end.z)
	var shut_y := sys.to_local(front).y
	var cover := sys.get_node_or_null("LidCollisionShape3D") as CollisionShape3D
	var pointer := sys.get_node_or_null("PointerArea/LidCollisionShape3D") as CollisionShape3D
	_ok(cover != null and pointer != null and not cover.disabled and not pointer.disabled, "psx/shut, the lid is solid")
	model.play_open()
	await _secs(0.6)
	_ok(absf(model.get_lid_angle_deg() - 53.0) < 0.5, "psx/OPEN springs the lid up", "%.1f deg" % model.get_lid_angle_deg())
	_ok(sys.to_local(lid.global_transform * Vector3(0, 0, lid.get_aabb().end.z)).y > shut_y + 0.10, "psx/its front edge goes UP")
	_ok(cover != null and cover.disabled and pointer.disabled, "psx/and a pointer reaches the disc well")
	var disc := await _loose(DISC_SCENE, {"systemid": "psx"})
	(sys.get_node("CartridgeSlot") as XRToolsSnapZone).pick_up_object(disc)
	await _secs(0.5)
	_near(sys.to_local(disc.global_position) - Vector3(0, RetroDisc.THICKNESS * 0.5, 0), at.call("DiscSeat"), 0.3, "psx/a disc rests on the turntable")
	var spindle := part.call("Spindle") as Node3D
	var stood := spindle.global_position
	var faced := spindle.global_basis.x
	model.spin_disc_mechanism(1.0)
	_ok(faced.dot(spindle.global_basis.x) < 0.6 and spindle.global_position.distance_to(stood) < 0.0001, "psx/the turntable turns on its own axis")
	model.play_close()
	await _secs(0.3)
	_ok(model.get_lid_angle_deg() < 0.5 and not cover.disabled, "psx/pushed shut, it is solid again")

	# A card, and the flap over its slot.
	var slot := sys.memcard_slots()[0] as XRToolsSnapZone
	var flap := part.call("MemoryCardFlap1") as Node3D
	var other := part.call("MemoryCardFlap2") as Node3D
	var card := await _loose(CARD_SCENE)
	_ok(absf(flap.rotation.x) < 0.01, "psx/the flap hangs shut over an empty slot")
	slot.pick_up_object(card)
	await _secs(0.5)
	_ok(flap.rotation.x > 1.2 and absf(other.rotation.x) < 0.01, "psx/a card swings its own slot's flap in, and no other", "%.0f deg" % rad_to_deg(flap.rotation.x))
	var card_at := sys.to_local(card.global_position)
	var mouth: Vector3 = at.call("MemoryCardSlot1")
	_ok(absf(card_at.z + 0.028 - mouth.z - 0.027) < 0.0008 and absf(card_at.x - mouth.x) < 0.0005 and absf(card_at.y - mouth.y) < 0.0005,
		"psx/the card stands 27 mm out of its slot", "%.1v mm" % (card_at * 1000.0))
	slot.drop_object()
	await _secs(0.4)
	_ok(absf(flap.rotation.x) < 0.01, "psx/taken out, the flap falls shut")

	model.on_power_on()
	var lens := (part.call("PowerLED") as MeshInstance3D).get_active_material(0) as BaseMaterial3D
	_ok(lens.emission_energy_multiplier > 0.5 and lens.emission.g > lens.emission.r * 2.0, "psx/switched on, the lamp is green")
	model.on_power_off()
	_ok(lens.emission_energy_multiplier == 0.0, "psx/switched off, it is dark")
	await _plug_seats(sys, PS1_PAD, 0.008, "psx")
	for n: Node in [sys, disc, card]:
		n.queue_free()
	await _frames(4)


## A pad's plug in the console's first socket: its connector `at_least` inside the front, its
## body and cord outside, and the right way up.
func _plug_seats(sys: RetroSystem, pad_path: String, at_least: float, what: String) -> void:
	var pad := await _loose(load(pad_path))
	var plug := pad.call("get_plug") as RigidBody3D
	sys.restore_controller_plug(0, plug)
	await _secs(0.4)
	var front := -INF
	var back := INF
	var mouth := INF
	for z: Node3D in sys.find_children("*", "XRToolsSnapZone", true, false):
		if (z as XRToolsSnapZone).picked_up_object == plug:
			mouth = sys.to_local(z.global_position).z
	for mi: MeshInstance3D in plug.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var box := (sys.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
		front = maxf(front, box.end.z)
		back = minf(back, box.position.z)
	_ok(is_finite(mouth) and mouth - back > at_least, what + "/a pad's plug goes into its socket", "%.1f mm in" % ((mouth - back) * 1000.0))
	_ok(front - mouth > 0.02, what + "/and its body stays outside", "%.1f mm out" % ((front - mouth) * 1000.0))
	_ok((sys.global_basis.inverse() * plug.global_basis.y).dot(Vector3.UP) > 0.99, what + "/the right way up")
	pad.queue_free()
	await _frames(4)


# --- the pads -------------------------------------------------------------------

func _pads() -> void:
	var press := 1 << 0
	for row: Array in [["nes", NES_PAD, {0: "BtnB", 8: "BtnA", 2: "BtnSelect", 3: "BtnStart"}], ["ps1", PS1_PAD, {}], ["dualshock", PS1_DUALSHOCK, {}]]:
		var pad := await _loose(load(row[1])) as AnimatedController
		var tag: String = "pads/%s: " % row[0]
		var box := (pad.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
		var shell := _bounds(pad, pad.get_node("Model") as Node3D)
		_ok(shell.get_center().length() < 0.02 and absf(shell.size.x - box.size.x) < 0.012, tag + "its box is its shell's",
			"shell %.1v mm, box %.1v" % [shell.size * 1000.0, box.size * 1000.0])
		var cord := pad.get_node("CableAttachPoint") as Node3D
		_ok(shell.grow(0.002).has_point(cord.position) and cord.position.z < shell.get_center().z, tag + "its cord leaves the shell's far edge")
		# Each button the core can be sent moves a part of its own, and only into the shell.
		var used := {}
		for bit in ([0, 2, 3, 8, 4, 5, 6, 7] if row[0] == "nes" else [0, 1, 2, 3, 8, 9, 10, 11, 12, 13, 4, 5, 6, 7]):
			var before := _poses(pad)
			pad.set_external_buttons(&"test", press << bit)
			await _secs(0.25)
			var moved: Array[String] = []
			var far := 0.0
			var went := Vector3.ZERO
			for mi: MeshInstance3D in before:
				var d := (mi.transform * mi.get_aabb().get_center()).distance_to((before[mi] as Transform3D) * mi.get_aabb().get_center())
				var from := (mi.get_parent() as Node3D).global_transform * ((before[mi] as Transform3D) * mi.get_aabb().get_center())
				went += pad.global_basis.inverse() * (mi.to_global(mi.get_aabb().get_center()) - from)
				if d > 0.0002 or not mi.transform.basis.is_equal_approx((before[mi] as Transform3D).basis):
					moved.append(String(mi.name))
					far = maxf(far, d)
			var key := ",".join(moved) + ("" if bit < 4 or bit > 7 or moved.is_empty() else "@%d" % bit)
			_ok(not moved.is_empty() and far < 0.004, tag + "button %d moves its part" % bit, "%s by %.1f mm" % [moved, far * 1000.0])
			if bit < 4 or bit > 7:  # an arm of the D-pad turns about its middle: control_poke_tests
				var into := Vector3.BACK if bit >= 10 else Vector3.DOWN  # a shoulder is squeezed toward the player
				_ok(went.normalized().dot(into) > 0.8, tag + "button %d goes into the shell" % bit, "%.2v mm" % (went * 1000.0))
			_ok(not used.has(key), tag + "button %d has a part of its own" % bit, key)
			used[key] = true
			if (row[2] as Dictionary).has(bit):
				_ok(moved.size() == 1 and moved[0] == row[2][bit], tag + "button %d is %s" % [bit, row[2][bit]], "%s" % [moved])
			pad.set_external_buttons(&"test", 0)
			await _secs(0.25)
			var back := true
			for mi: MeshInstance3D in before:
				back = back and mi.transform.origin.distance_to((before[mi] as Transform3D).origin) < 0.0002
			_ok(back, tag + "button %d comes back" % bit)
		pad.queue_free()
		await _frames(3)


func _poses(root: Node) -> Dictionary:
	var out := {}
	for mi: MeshInstance3D in root.get_node("Model").find_children("*", "MeshInstance3D", true, false):
		if mi.mesh != null:
			out[mi] = mi.transform
	return out


func _bounds(frame: Node3D, root: Node3D) -> AABB:
	var acc := AABB()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh != null:
			var b := (frame.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
			acc = b if acc.size == Vector3.ZERO else acc.merge(b)
	return acc
