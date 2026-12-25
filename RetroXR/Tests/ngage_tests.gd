## Nokia's N-Gage and N-Gage QD (docs/dev/ngage.md): the platform's tables, the two stand-ins, their keys, batteries
## and game cards, and the headset.
##
##   godot --headless --path RetroXR res://Tests/ngage_tests.tscn
##   godot --headless --path RetroXR res://Tests/ngage_tests.tscn -- --only=card
##
## Groups:
##   tables/   what makes `symbian` a machine: its folder names, card, core, models, headset, charger
##   body/     the rounded body's mesh is closed, its pocket cut and clear of its corners
##   keys/     each cap's button; a digit with no button sends its key once down and once up; a key from anywhere
##             moves its cap; switched off, everything lets go
##   battery/  the bay is empty when fresh, takes its own phone's size only, seats it flat whatever way it was held,
##             and runs the phone; the charger alone does not
##   card/     the N-Gage's card is shut in by the cover, the QD's never is; both seat inside the body
##   headset/  the 2.5 mm plug fits the phones and no 3.5 mm jack; it carries the sound, wears and comes off
extends "res://Tests/test_suite.gd"

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const HEADSET := "res://Scenes/Objects/appliances/ngage_headset.tscn"
const PHONES := [["", "ngage_primitive.tscn", "BL5C"], ["ngage_qd_primitive", "ngage_qd_primitive.tscn", "BL6C"]]

var _only := ""
var _spawned: Array[Node] = []


func _ready() -> void:
	suite_tag = "ngage"
	get_tree().current_scene = self
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[ngage] TIMEOUT")
		get_tree().quit(1))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only = arg.split("=")[1]
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.6, 2)
	add_child(cam)
	cam.current = true
	for c: Array in [["tables", _t_tables], ["body", _t_body], ["keys", _t_keys], ["battery", _t_battery],
			["card", _t_card], ["headset", _t_headset]]:
		if not _only.is_empty() and not String(c[0]).begins_with(_only):
			continue
		await (c[1] as Callable).call()
		await _clear()
	_finish()


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame


func _clear() -> void:
	for n in _spawned + get_tree().get_nodes_in_group("spawned"):
		if is_instance_valid(n) and not (n as Node).is_queued_for_deletion():
			(n as Node).queue_free()
	_spawned.clear()
	await _wait(4)


func _phone(model_id: String) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "symbian"
	sys.model_id = model_id
	sys.freeze = true
	sys.position = Vector3(_spawned.size() * 2.0, 1, 0)
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	return sys


func _model(sys: RetroSystem) -> RetroSystemModelNGage:
	return sys.get_model() as RetroSystemModelNGage


func _cover_zone(sys: RetroSystem) -> XRToolsSnapZone:
	return CoverSlots.of(sys).slot(_model(sys).cover_socket())


func _cell(type: String) -> BatteryCell:
	var cell := ScenePersistence.instantiate(type) as BatteryCell
	cell.freeze = true
	cell.position = Vector3(0, 3, 0)
	add_child(cell)
	_spawned.append(cell)
	return cell


# ── tables/ ───────────────────────────────────────────────────────────────────

func _t_tables() -> void:
	_eq(SystemModelRegistry.resolve("", "symbian").get("id", ""), "ngage_primitive", "tables/a phone is the N-Gage by default")
	_eq(MediaDimensions.cart_size("symbian"), Vector3(0.024, 0.032, 0.0014), "tables/its card is an MMC, 24 x 32 x 1.4 mm")
	for slug: String in ["ngage", "n-gage", "symbian"]:
		_eq(RommPlatforms.systemid_for({"slug": slug}), "symbian", "tables/RomM's %s is symbian" % slug)
	_eq(SystemIds.systemid_for_folder("ngage"), "symbian", "tables/a ROM folder named ngage is symbian's")
	var text := FileAccess.get_file_as_string("res://libretro-core-info-retroxr/eka2l1_libretro.info")
	_ok(text.contains('systemid = "symbian"') and text.contains("n-gage") and text.contains("|zip|"),
		"tables/the core's info names the system and takes a zipped card")
	for row: Array in [["ngage_primitive", "BL-5C"], ["ngage_qd_primitive", "BL-6C"]]:
		var power := PowerProfiles.for_machine(row[0], "symbian")
		_ok(str(power.get("cells", "")).ends_with(row[1]) and str(power.get("brick", "")) == "nokia_ac_adapter"
			and bool(power.get("charges_only", false)), "tables/%s runs on a %s and has Nokia's charger" % row, str(power))
	for type: String in ["battery_bl5c", "battery_bl6c", "ngage_headset"]:
		var obj := ScenePersistence.instantiate(type)
		_ok(obj != null, "tables/%s can be spawned and loaded" % type)
		if obj != null:
			obj.free()


# ── body/ ─────────────────────────────────────────────────────────────────────

func _t_body() -> void:
	for row: Array in PHONES:
		var sys := _phone(row[0])
		await _wait(10)
		var model := _model(sys)
		_ok(model != null and model.scene_file_path.get_file() == row[1], "body/%s is worn" % row[1])
		if model == null:
			continue
		var body := model.get_node_or_null("RoundedBody") as MeshInstance3D
		_ok(body != null and not (model.get_node("HandheldBody") as Node3D).visible, "body/%s draws its rounded body" % row[1])
		_ok(body.mesh.get_aabb().size.is_equal_approx(model.body_size), "body/%s's is the box's size" % row[1],
			str(body.mesh.get_aabb().size))
		# Closed: every edge is shared by an even number of triangles, facing away from the solid (its signed
		# volume is the slab less its pocket).
		var faces := body.mesh.get_faces()
		var volume := 0.0
		for i in range(0, faces.size(), 3):
			# Godot winds clockwise as seen from outside, so the sign turns.
			volume -= faces[i].dot(faces[i + 1].cross(faces[i + 2])) / 6.0
		var s := model.body_size
		var r := 0.026 if model.qd else 0.024
		var hole := Rect2(-0.02845, -0.018, 0.056, 0.036) if model.qd else Rect2(-0.042, -0.0275, 0.0725, 0.055)
		var solid := (s.x * s.z - (4.0 - PI) * r * r) * s.y - hole.get_area() * 0.0083
		_ok(absf(volume - solid) < solid * 0.01, "body/%s is a closed slab with its pocket cut" % row[1],
			"%.0f mm3, want %.0f" % [volume * 1e9, solid * 1e9])
		var ring := PocketedSlab.outline(Vector2(s.x, s.z) * 0.5, r)
		var inside := true
		for c: Vector2 in [hole.position, hole.end, Vector2(hole.position.x, hole.end.y), Vector2(hole.end.x, hole.position.y)]:
			inside = inside and Geometry2D.is_point_in_polygon(c, ring)
		_ok(inside, "body/%s's pocket is inside its rounded outline" % row[1])


# ── keys/ ─────────────────────────────────────────────────────────────────────

func _t_keys() -> void:
	for row: Array in PHONES:
		var sys := _phone(row[0])
		await _wait(10)
		var model := _model(sys)
		sys.set_process(false)
		sys.get_node("HandheldInput").set_process(false)
		var seen: Array = []
		sys.core_key_sink = func(code: int, down: bool) -> void: seen.append([code, down])
		sys.is_powered_on = true
		model.poke_merge(0, 0, 0, 0, 0, 1)
		var bits := {}
		var dead := 0
		for t: Dictionary in model._poke.targets:
			if t.has("bit"):
				bits[int(t["bit"])] = str((t["node"] as Node).name)
			elif not t.has("rocker") and not t.has("code") and not t.has("src"):
				dead += 1
		_eq(bits.get(ControllerBindings.JOYPAD_B), "Key5", "keys/%s: B is the 5" % row[2])
		_eq(bits.get(ControllerBindings.JOYPAD_Y), "Key7", "keys/%s: Y is the 7" % row[2])
		_eq(bits.get(ControllerBindings.JOYPAD_START), "KeySend", "keys/%s: START is Send" % row[2])
		_eq(bits.has(ControllerBindings.JOYPAD_A), model.qd, "keys/%s: only the QD has an OK key" % row[2])
		_eq(dead, 1 if model.qd else 3, "keys/%s: Edit%s send nothing" % [row[2], "" if model.qd else ", Music and Radio"])
		# A fingertip on the 3, through the real press test.
		var hand := Node3D.new()
		var tip := Node3D.new()
		tip.name = "PokeTip"
		hand.add_child(tip)
		add_child(hand)
		_spawned.append(hand)
		var hands: Array[Node3D] = [hand]
		model._poke.set_controllers(hands)
		var poke_pref := AppPrefs.poke_controls
		AppPrefs.poke_controls = true
		var cap := model.get_node("Key3") as Node3D
		var rest := cap.position.y
		hand.global_position = cap.global_position + Vector3(0, 0.001, 0)
		for i in 30:
			await get_tree().process_frame
			model._poke.invalidate()
			model.poke_merge(0, 0, 0, 0, 0, 1)
			model.animate_controls(0, Vector2.ZERO, Vector2.ZERO)
		_eq(seen, [[51, true]], "keys/%s: a finger on the 3 presses RETROK_3, once" % row[2])
		_ok(cap.position.y < rest - 0.0006, "keys/%s: and its cap is in" % row[2])
		hand.global_position = Vector3(0, -10, 0)
		for i in 60:
			await get_tree().process_frame
			model._poke.invalidate()
			model.poke_merge(0, 0, 0, 0, 0, 1)
			model.animate_controls(0, Vector2.ZERO, Vector2.ZERO)
		_eq(seen, [[51, true], [51, false]], "keys/%s: let go, it is released, once" % row[2])
		_ok(absf(cap.position.y - rest) < 0.0001, "keys/%s: and its cap is out" % row[2])
		AppPrefs.poke_controls = poke_pref
		# A keyboard's keypad 8 and *, and the button that is the 5.
		sys._core_key(264, true)
		sys._core_key(268, true)
		for i in 30:
			model.animate_controls(1 << ControllerBindings.JOYPAD_B, Vector2.ZERO, Vector2.ZERO)
		for name_in: String in ["Key8", "KeyStar", "Key5"]:
			_ok((model.get_node(name_in) as Node3D).position.y < rest - 0.0006, "keys/%s: %s goes in with its key" % [row[2], name_in])
		_ok(absf((model.get_node("Key9") as Node3D).position.y - rest) < 0.0001, "keys/%s: and the 9 beside them does not" % row[2])
		model.on_power_off()
		for i in 60:
			model.animate_controls(0, Vector2.ZERO, Vector2.ZERO)
		_ok(absf((model.get_node("Key8") as Node3D).position.y - rest) < 0.0001, "keys/%s: switched off, the caps come out" % row[2])
		sys.is_powered_on = false


# ── battery/ ──────────────────────────────────────────────────────────────────

func _t_battery() -> void:
	for row: Array in PHONES:
		var sys := _phone(row[0])
		await _wait(20)
		var model := _model(sys)
		var seat := "Battery%s1" % row[2]
		var slots := CellSlots.of(sys)
		_ok(slots != null and slots.seats() == [seat], "battery/%s: one seat, %s" % [row[1], seat])
		if slots == null or slots.slot(seat) == null:
			continue
		_ok(slots.cells().is_empty(), "battery/%s: a fresh phone's bay is empty" % row[1])
		var input := PowerInput.of(sys)
		_ok(input != null and input.inlets().is_empty(), "battery/%s: its charger's jack does not run it" % row[1])
		_ok(not bool(input.own_supply().get("supplied", true)), "battery/%s: with no battery it has no power" % row[1],
			str(input.own_supply()))
		_ok(slots.is_blocked(), "battery/%s: the cover shuts the bay" % row[1])
		_cover_zone(sys).drop_object()
		await _wait(6)
		_ok(not slots.is_blocked(), "battery/%s: the cover off, it is open" % row[1])
		var zone := slots.slot(seat)
		var other := _cell("battery_bl6c" if row[2] == "BL5C" else "battery_bl5c")
		var cell := _cell("battery_" + str(row[2]).to_lower())
		_ok(cell.is_in_group(zone.snap_require) and not other.is_in_group(zone.snap_require),
			"battery/%s: it takes its own battery and not the other phone's" % row[1])
		cell.rotation = Vector3(0.3, 0.2, 1.9)
		zone.pick_up_object(cell)
		await _wait(30)
		var at := model.global_transform.affine_inverse() * cell.global_transform
		_ok(at.basis.y.dot(Vector3.DOWN) > 0.999, "battery/%s: held rolled over, it still goes in face out" % row[1], str(at.basis.y))
		var toward := Vector3.RIGHT if model.qd else Vector3.FORWARD
		_ok(at.basis.z.dot(toward) > 0.999, "battery/%s: its contacts on the phone's" % row[1], str(at.basis.z))
		var pack := at * AABB(-RetroSystemModelNGage.PACK * 0.5, RetroSystemModelNGage.PACK)
		var back := -model.body_size.y * 0.5
		_ok(pack.position.y > back + BatteryBay.COVER_THICK, "battery/%s: it lies under where the cover goes" % row[1])
		_ok(bool(input.own_supply().get("supplied", false)), "battery/%s: and the phone has power" % row[1], str(input.own_supply()))


# ── card/ ─────────────────────────────────────────────────────────────────────

func _t_card() -> void:
	for row: Array in PHONES:
		var sys := _phone(row[0])
		await _wait(20)
		var model := _model(sys)
		var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
		_eq(slot.enabled, model.qd, "card/%s: with the cover on the slot is %s" % [row[1], "open" if model.qd else "shut"])
		_cover_zone(sys).drop_object()
		await _wait(6)
		_ok(slot.enabled, "card/%s: with it off the slot is open" % row[1])
		var cart := CART_SCENE.instantiate() as RetroCartridge
		cart.systemid = "symbian"
		cart.position = Vector3(0, 3, 0)
		add_child(cart)
		cart.add_to_group("spawned")
		_spawned.append(cart)
		await _wait(4)
		_ok(sys.accepts_media(cart), "card/%s: takes an N-Gage card" % row[1])
		sys.restore_cartridge(cart)
		await _wait(30)
		var at := model.global_transform.affine_inverse() * cart.global_transform
		_ok(at.basis.z.dot(Vector3.DOWN) > 0.99, "card/%s: its label is toward the back" % row[1], str(at.basis.z))
		var grip := Vector3.BACK if model.qd else Vector3.RIGHT
		_ok(at.basis.y.dot(grip) > 0.99, "card/%s: its contacts are in" % row[1], str(at.basis.y))
		var box := at * AABB(-model.cart_size * 0.5, model.cart_size)
		var half := model.body_size * 0.5
		if model.qd:
			var proud := box.end.z - half.z
			_ok(proud > 0.006 and proud < 0.012, "card/qd: a stub stands out of the bottom edge", "%.1f mm" % (proud * 1000.0))
		else:
			_ok(AABB(-half, model.body_size).encloses(box), "card/original: all of it is inside the phone", str(box))
			_ok(cart.enabled, "card/original: bared, it can be taken")
			var cover := get_tree().get_nodes_in_group(PortCover.group_for(model.cover_socket()))[0] as Node3D
			_cover_zone(sys).pick_up_object(cover)
			await _wait(6)
			_ok(not cart.enabled and not slot.enabled, "card/original: the cover back on, it cannot")
			_ok((cart.get_node("PointerArea/CollisionShape3D") as CollisionShape3D).disabled,
				"card/original: nor is it in the pointer's way to the cover")
			_cover_zone(sys).drop_object()
			await _wait(6)
		slot.drop_object()
		await _wait(6)
		_ok(cart.enabled and not (cart.get_node("PointerArea/CollisionShape3D") as CollisionShape3D).disabled,
			"card/%s: out, it is a card like any other" % row[1])


# ── headset/ ──────────────────────────────────────────────────────────────────

func _t_headset() -> void:
	for row: Array in PHONES:
		var sys := _phone(row[0])
		var gb := SYSTEM_SCENE.instantiate() as RetroSystem
		gb.systemid = "gb"
		gb.freeze = true
		gb.position = Vector3(0, 1, 4)
		add_child(gb)
		_spawned.append(gb)
		var set_ := (load(HEADSET) as PackedScene).instantiate() as Earphones
		set_.position = Vector3(0, 1, 1)
		add_child(set_)
		_spawned.append(set_)
		var body := set_.get_node("Body") as RigidBody3D
		body.freeze = true
		await _wait(40)
		var plug := set_.get_node("PlugB0") as RcaPlug
		var jack := sys.get_node_or_null("PhonesOut") as TrsPort
		var gb_jack := gb.get_node_or_null("PhonesOut") as TrsPort
		_ok(jack != null and plug.is_in_group(jack.snap_require), "headset/%s: its plug fits the phone" % row[1])
		_ok(gb_jack != null and not plug.is_in_group(gb_jack.snap_require), "headset/%s: and no 3.5 mm jack" % row[1])
		_ok(plug.cable_exit_axis.dot(Vector3.DOWN) > 0.99, "headset/%s: the cord leaves the plug at a right angle" % row[1],
			str(plug.cable_exit_axis))
		if jack == null:
			continue
		jack.pick_up_object(plug)
		await _wait(35)
		_eq(sys.audio_route()["tv"], set_, "headset/%s: plugged in, it carries the phone's sound" % row[1])
		var lying := set_.get_speaker_positions()
		_ok(lying[0].distance_to(body.global_position) < 0.2, "headset/%s: out of the buds" % row[1])
		var cam := get_viewport().get_camera_3d()
		set_.put_on(cam)
		await _wait(3)
		var ears := set_.get_speaker_positions()
		var left := cam.global_transform.affine_inverse() * ears[0]
		var right := cam.global_transform.affine_inverse() * ears[1]
		_ok(left.x < -0.06 and right.x > 0.06 and absf(left.y) < 0.05, "headset/%s: worn, one bud is in each ear" % row[1],
			"%s %s" % [left, right])
		_ok((set_.get_node("Body/Model/Button") as Node3D).position.y < -0.2, "headset/%s: the button hanging below" % row[1])
		set_.take_off()
		await _wait(3)
		_ok(not set_.worn and (set_.get_node("Body/Model/Button") as Node3D).position.is_zero_approx(),
			"headset/%s: off again, it is in its bundle" % row[1])
		jack.drop_object()
		await _wait(10)
		_ok(sys.audio_route()["tv"] == null, "headset/%s: pulled, the phone plays by itself" % row[1])
		await _clear()
