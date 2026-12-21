## R.O.B. self-tests: the robot, its two sets and what it reads off the screen.
## Headless, no core, no ROM: the screen is fed to the decoder as the brightness
## values libretro-godot's frame-luma watch gives (the frames below were MEASURED off
## Gyromite and Stack-Up on fceumm, DevTools/input/rob_flash_probe), and the robot is
## driven by the same commands.
##
##     "$godot" --headless --path RetroXR res://Tests/rob_tests.tscn [-- --only=grip]
##
## Groups:
##   decode/ each measured command frame decodes to its command; the TEST aiming
##           stream blinks; game screens, a broken frame and unread frames do not
##   drive/  power-on seeks home; turn, lift and arms step and clamp; CLOSE stops at
##           the hands' stop; LED; a full queue drops; off forgets the queue
##   rig/    the stand-in has the model's every node; the parallelogram keeps the
##           hands' heading; closed, the hands' faces are 5.1 mm apart
##   reach/  every seat of a keyed piece lies under the closed hands at one of the
##           robot's turn and lift stops (the model's layout, held to the grip's reach)
##   eye/    the view rule (cone, reach, which way the glass faces); a real set: on and
##           in view is seen, off or behind a wall is not
##   grip/   the Gyromite cycle on a robot fitted with the Gyro Set: a gyro from the
##           holder, spun on the spinner, set on the red cap: the pad standing in the
##           tray sends A to its port; slowed, the gyro falls off and A lets go. Bare
##           hands take nothing
##   hand/   a hand attachment let go at a robot's hand slips on; taken off, it is off
##   key/    a piece let go at its slot keys in; one whose slot is taken does not
##   trash/  the robot deleted (Vanish: it shrinks and sinks 0.3 s first) sets its pieces
##           loose where they stand and the pad in the tray stays; the tray deleted
##           lets its pad go at once (both were dragged through the floor)
##   fits/   the menu's "Goes onto the R.O.B." asks RobSets.fits_on: a bare robot takes
##           either set; one wearing a set, a piece in any slot or a hand, takes neither
##   save/   the robot and every piece are written, validate and come back where they
##           were (a gyro in its cup, the hands on, the pad in the tray, the motors)
##   debug/  the menu's Debug tab: its buttons are the screen's commands (refused off,
##           each moving its motor on); it says which set the robot sees and why each
##           other set is not seen (off, blocked); the real menu offers the tab
##   spawn/  the NES and Famicom cards offer the robot and the sets; each type builds
extends "res://Tests/test_suite.gd"

const ROB_SCENE := preload("res://Scenes/Objects/peripherals/rob/nes_rob.tscn")
const NES_PAD_SCENE := preload("res://Scenes/Objects/controllers/nes/nes_controller.tscn")
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const TV_SCENE := preload("res://Scenes/Objects/tv.tscn")

## Each command frame exactly as the games flashed it (rob_flash_probe on fceumm,
## 2026-12-11): Gyromite's DIRECT mode for UP DOWN LEFT RIGHT A B, Stack-Up's for
## up1, down1. 0 = a black frame, 1 = the green one.
const MEASURED := {
	"0001010111011": RobDecoder.UP2,
	"0001011111011": RobDecoder.DOWN2,
	"0001010111010": RobDecoder.LEFT,
	"0001011101010": RobDecoder.RIGHT,
	"0001011101110": RobDecoder.OPEN,
	"0001010111110": RobDecoder.CLOSE,
	"0001011111010": RobDecoder.UP1,
	"0001010101110": RobDecoder.DOWN1,
}
const GREEN := 0.64
const SCREEN := 0.17

var _only := ""
var _spawned: Array[Node] = []
var _sim_before := false


class PortTap extends Node:
	var last_btn := -1
	func filter_port_input(_port: int, pad: Dictionary) -> Dictionary:
		last_btn = int(pad.get("btn", 0))
		return pad


func _ready() -> void:
	suite_tag = "rob"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
	get_tree().create_timer(240.0, true, false, true).timeout.connect(func() -> void:
		print("[rob] TIMED OUT")
		get_tree().quit(1))
	get_tree().current_scene = self
	_sim_before = AppPrefs.power_simulation
	AppPrefs.power_simulation = false
	for group: String in ["decode", "drive", "rig", "reach", "eye", "grip", "fall", "loose", "stack", "knock", "top", "bay", "cord", "hand", "key", "laser", "preview", "pusher", "menu", "save", "spawn", "audio", "trash", "fits", "debug"]:
		if _only.is_empty() or _only == group:
			await call("_group_" + group)
			await _clear()
	AppPrefs.power_simulation = _sim_before
	Engine.time_scale = 1.0
	_finish()


## Carry `p` by the laser to `to` and let it go there, as function_pickup does:
## ray_holder set, ray_grabbed, moved, ray_holder cleared, ray_dropped.
func _ray_carry(p: XRToolsPickable, to: Transform3D) -> void:
	var by := Node3D.new()
	add_child(by)
	p.ray_holder = by
	p.ray_grabbed.emit(p, by)
	await _wait(2)
	p.global_transform = to
	await _wait(2)
	p.ray_holder = null
	p.ray_dropped.emit(p)
	await _wait(3)
	by.queue_free()


## Carried by the laser (or the desktop's hand), which says only ray_grabbed and
## ray_dropped: a piece taken off the robot and let go near its slot keys back in,
## a hand attachment goes back on its hand, a pad stands in the gyro tray.
func _group_laser() -> void:
	var rob := _robot()
	await _wait(3)
	var holder := RobSets.make("rob_gyro_holder", {}) as RobPiece
	_add(holder)
	await _wait(2)
	holder.key_into(rob, holder.key_slot())
	await _wait(2)
	var slot := rob.slot_anchor(holder.key_slot()).global_transform * holder.anchor_local(holder.key_anchor()).affine_inverse()
	await _ray_carry(holder, slot.translated(Vector3(0, 0.5, 0.4)))
	_ok(holder.mode == RobPiece.FREE, "laser/taken off by the laser, the holder is loose", RobPiece.MODE_NAMES[holder.mode])
	await _ray_carry(holder, slot * Transform3D(Basis(Vector3.UP, deg_to_rad(40)), Vector3(0.05, 0.02, 0.04)))
	_ok(holder.mode == RobPiece.KEYED and holder.host() == rob, "laser/let go by the laser 7 cm and 40 deg off its slot, it keys back in",
		RobPiece.MODE_NAMES[holder.mode])
	var hand := RobSets.make("rob_hand", {"kind": "gyro", "side": "l"}) as RobHandAttachment
	_add(hand)
	await _wait(2)
	var near := hand.global_transform
	near.origin += rob.grip_anchor(hand.side).global_position + Vector3(0.03, 0.03, 0.0) - hand.anchor_global("HandSocketAnchor")
	await _ray_carry(hand, near)
	_ok(hand.mode == RobPiece.ON_HAND and rob.hand_on(hand.side) == hand, "laser/a gyro hand let go by the laser by R.O.B.'s left hand goes on it",
		RobPiece.MODE_NAMES[hand.mode])
	var tray := RobSets.make("rob_gyro_tray", {}) as RobGyroTray
	_add(tray)
	await _wait(2)
	tray.key_into(rob, tray.key_slot())
	var pad := _add(NES_PAD_SCENE.instantiate() as Node3D, Vector3(0.5, 0.3, 0.5)) as AnimatedController
	await _wait(4)
	var stand := tray.anchor_xform("ControllerAnchor") * tray.pad_stand(pad)
	await _ray_carry(pad, Transform3D(pad.global_basis, stand.origin + Vector3(0.04, 0.05, 0.03)))
	await _wait(2)
	_ok(tray.standing_pad() == pad, "laser/an NES pad let go by the laser by the gyro tray stands in it")
	await _clear()
	await _laser_takes()


## What a hand's laser meets first aimed at `at` along `way`: XRToolsFunctionPointer's own mask, and the pickable
## XRToolsFunctionPickup makes of it, or the control itself.
func _laser_at(at: Vector3, way: Vector3) -> Node:
	var q := PhysicsRayQueryParameters3D.create(at - way * 0.8, at + way * 0.05, XRToolsFunctionPointer.DEFAULT_MASK)
	q.collide_with_areas = true
	var hit: Dictionary = (_spawned[0] as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
	return hit.collider as Node if not hit.is_empty() else null


## The laser meets R.O.B. and each piece, loose and in its place, and their switches before them. Only the desktop's
## pointer did: no body of theirs was on the laser's layer.
func _laser_takes() -> void:
	var down := Vector3(0.0, -0.5, -0.85).normalized()
	var missed: Array[String] = []
	var made := {}
	var x := 1.0
	for id: String in ["rob_block", "rob_block_tray", "rob_gyro", "rob_gyro_holder", "rob_gyro_spinner", "rob_gyro_tray", "rob_hand"]:
		var piece := RobSets.make(id, {}) as RobPiece
		piece.freeze = true
		_add(piece, Vector3(x, 1.0, 0.0))
		made[id] = piece
		x += 0.6
	var rob := _robot(Vector3(0.0, 1.0, 0.0))
	await _wait(3)
	for node: Node3D in made.values() + [rob]:
		var col := node.find_children("*", "CollisionShape3D", false, false)[0] as CollisionShape3D
		var got := _laser_at(col.global_position, down)
		if got != node:
			missed.append("%s: %s" % [node.name, got])
	_ok(missed.is_empty(), "laser/a hand's laser takes R.O.B. and every piece lying loose", str(missed))
	var spinner := made["rob_gyro_spinner"] as RobPiece
	var tray := made["rob_block_tray"] as RobPiece
	var gyro := made["rob_gyro"] as RobPiece
	var block := made["rob_block"] as RobPiece
	spinner.key_into(rob, spinner.key_slot())
	tray.key_into(rob, 3)
	gyro.seat_on(spinner, spinner.seat_names()[0])
	block.seat_on(tray, tray.seat_names()[0])
	await _wait(3)
	missed.clear()
	for piece: RobPiece in [gyro, block]:
		var got := _laser_at(piece.global_position + Vector3.UP * 0.01, Vector3.DOWN)
		if got != piece:
			missed.append("%s: %s" % [piece.name, got])
	_ok(missed.is_empty(), "laser/and a gyro on the spinner and a block on its tray, not what they stand on", str(missed))
	var power := rob.find_child("PowerSwitch", true, false) as Node3D
	var spin := spinner.find_child("SpinnerSwitch", true, false) as Node3D
	var at_power := _laser_at(power.global_position, rob.global_basis.z.normalized())
	var at_spin := _laser_at(spin.global_position, -spinner.global_basis.z.normalized())
	_ok(at_power == power and at_spin == spin, "laser/their power switches are met before the bodies they are on", "%s, %s" % [at_power, at_spin])


## Held near where it would go, it is drawn there (XRToolsGrabDriver.own_seat_pose,
## the snap preview's hook): and let go at that pose, it goes exactly there.
func _group_preview() -> void:
	var rob := _robot()
	await _wait(3)
	var spinner := RobSets.make("rob_gyro_spinner", {}) as RobPiece
	_add(spinner, Vector3(0.5, 0, 0.5))
	await _wait(2)
	var slot := spinner._key_pose(rob, 1)
	var near := slot * Transform3D(Basis(Vector3.UP, deg_to_rad(30)), Vector3(0.04, 0.03, -0.02))
	var pose: Variant = XRToolsGrabDriver.own_seat_pose(spinner, near)
	_ok(pose is Transform3D and (pose as Transform3D).origin.distance_to(slot.origin) < 0.0005,
		"preview/held 5 cm and 30 deg off slot 1, the spinner is drawn keyed in it")
	_ok(XRToolsGrabDriver.own_seat_pose(spinner, slot.translated(Vector3(0, 0.4, 0))) == null, "preview/held 40 cm away, nothing is drawn")
	spinner.global_transform = pose
	await _wait(2)
	spinner.settle()
	await _wait(2)
	_ok(spinner.mode == RobPiece.KEYED and spinner.global_transform.origin.distance_to((pose as Transform3D).origin) < 0.0005,
		"preview/let go where it was drawn, it keys in right there")
	_ok(spinner.seat_preview(slot) == null, "preview/a piece already keyed draws no preview")
	# The grab driver's own preview step (what a hand's hold runs, the C++ tick too)
	# pulls a held piece into the pose: a spinner loose again, held near slot 1.
	spinner.take_off()
	await _wait(2)
	var driver := XRToolsGrabDriver.new()
	driver.target = spinner
	add_child(driver)
	_spawned.append(driver)
	var drawn := near
	for i in 30:
		drawn = driver._preview_step(near, 1.0 / 60.0)
	_ok(drawn.origin.distance_to(slot.origin) < 0.001, "preview/the grab driver draws the held spinner in slot 1",
		"%.1f mm off" % (drawn.origin.distance_to(slot.origin) * 1000.0))
	var away := slot.translated(Vector3(0, 0.4, 0))
	for i in 30:
		drawn = driver._preview_step(away, 1.0 / 60.0)
	_ok(drawn.origin.distance_to(away.origin) < 0.001, "preview/moved away, it goes back to the hand")
	var tray := RobSets.make("rob_block_tray", {}) as RobBlockTray
	_add(tray, Vector3(-0.5, 0, 0.5))
	await _wait(2)
	var s4 := tray._key_pose(rob, 4)
	var tp: Variant = tray.seat_preview(s4.translated(Vector3(0.02, 0.02, 0.0)))
	_ok(tp is Transform3D and (tp as Transform3D).origin.distance_to(s4.origin) < 0.0005, "preview/a block tray is drawn in the slot it is held over (4)")
	var hand := RobSets.make("rob_hand", {"kind": "block", "side": "r"}) as RobHandAttachment
	_add(hand, Vector3(0.3, 0.3, 0.5))
	await _wait(2)
	var on := rob.grip_anchor("r").global_transform * hand.anchor_local("HandSocketAnchor").affine_inverse()
	var hp: Variant = hand.seat_preview(on.translated(Vector3(0.02, 0.0, 0.02)))
	_ok(hp is Transform3D and (hp as Transform3D).origin.distance_to(on.origin) < 0.0005, "preview/a block hand is drawn on R.O.B.'s right hand")
	var block := RobSets.make("rob_block", {"block_color": 1}) as RobBlock
	_add(block, Vector3(0.0, 0.3, 0.6))
	await _wait(2)
	tray.key_into(rob, 4)
	await _wait(2)
	var dish := tray.anchor_xform("BlockSeatAnchor")
	var bp: Variant = block.seat_preview(dish.translated(Vector3(0.02, 0.03, 0)))
	_ok(bp is Transform3D and (bp as Transform3D).origin.distance_to(dish.origin) < 0.0005, "preview/a block is drawn on the tray's dish")
	var gtray := RobSets.make("rob_gyro_tray", {}) as RobGyroTray
	_add(gtray)
	await _wait(2)
	gtray.key_into(rob, gtray.key_slot())
	var pad := _add(NES_PAD_SCENE.instantiate() as Node3D, Vector3(0.6, 0.3, 0.6)) as AnimatedController
	await _wait(4)
	var stand := gtray.anchor_xform("ControllerAnchor") * gtray.pad_stand(pad)
	var pp: Variant = XRToolsGrabDriver.own_seat_pose(pad, Transform3D(pad.global_basis, stand.origin + Vector3(0.05, 0.04, 0)))
	_ok(pp is Transform3D and (pp as Transform3D).origin.distance_to(stand.origin) < 0.0005, "preview/an NES pad held by the tray is drawn standing in it")
	gtray.stand_pad(pad)
	await _wait(2)
	_ok(XRToolsGrabDriver.own_seat_pose(pad, Transform3D(pad.global_basis, stand.origin)) == null, "preview/with a pad in it, the tray draws no other")
	# Lifted out, the pad is not drawn back into the rail until carried out of reach.
	pad.picked_up.emit(pad)
	await _wait(1)
	_ok(XRToolsGrabDriver.own_seat_pose(pad, Transform3D(pad.global_basis, stand.origin)) == null, "preview/a pad just lifted out is not drawn back in")
	XRToolsGrabDriver.own_seat_pose(pad, Transform3D(pad.global_basis, stand.origin + Vector3(0, 0.3, 0)))
	_ok(XRToolsGrabDriver.own_seat_pose(pad, Transform3D(pad.global_basis, stand.origin)) is Transform3D, "preview/carried away and brought back, it is")
	# A gyro spun up on the spinner and taken: it comes out (it used to be drawn back
	# into the cup, so on a desk it could not be lifted), and back in later.
	var sp2 := RobSets.make("rob_gyro_spinner", {}) as RobGyroSpinner
	_add(sp2)
	var gy := RobSets.make("rob_gyro", {}) as RobGyro
	_add(gy)
	await _wait(2)
	sp2.key_into(rob, 1)
	gy.seat_on(sp2, sp2.seat_names()[0])
	sp2.switch_slider().set_value(1.0)
	await _wait(10)
	var cup := gy.global_transform
	gy.picked_up.emit(gy)
	await _wait(1)
	_ok(gy.mode == RobPiece.FREE and gy.seat_preview(cup) == null, "preview/a gyro taken off the running spinner is not drawn back into its cup")
	gy.global_transform = cup.translated(Vector3(0, 0.04, 0.0))
	gy.settle()
	_ok(gy.mode == RobPiece.FREE, "preview/let go 4 cm above it, it stays loose")
	gy.seat_on(sp2, sp2.seat_names()[0])
	await _wait(2)
	gy.picked_up.emit(gy)
	_ok(gy.seat_preview(gy.global_transform.translated(Vector3(0, 0.015, 0))) == null, "preview/lifted out again, the cup is not drawn")
	gy.global_transform = cup.translated(Vector3(0.005, 0.015, 0.0))
	gy.settle()
	await _wait(2)
	_ok(gy.mode == RobPiece.SEATED and gy.host() == sp2, "preview/set back down right over the cup it came from, it goes back in (it fell through)",
		RobPiece.MODE_NAMES[gy.mode])
	gy.picked_up.emit(gy)
	gy.seat_preview(cup.translated(Vector3(0, 0.3, 0)))
	_ok(gy.seat_preview(cup) is Transform3D, "preview/carried away and brought back, the cup is drawn again")


## The stand-in tray's pushers meet the pad's own A and B caps: centred on each, clear
## of it at rest, into it with its cap down (the press the core gets).
func _group_pusher() -> void:
	var tray := RobSets.make("rob_gyro_tray", {}) as RobGyroTray
	_add(tray)
	tray.freeze = true  # in use it is keyed into the robot; loose and falling, the pad trails it a tick
	var pad := _add(NES_PAD_SCENE.instantiate() as Node3D, Vector3(0.5, 0.3, 0.5)) as AnimatedController
	await _wait(4)
	tray.stand_pad(pad)
	await _wait(3)
	var inv := pad.global_transform.affine_inverse()
	# ControllerAnchor stays on the actuator centerline. The rail and pad are offset together.
	var rail_inv := tray.anchor_xform("ControllerAnchor").affine_inverse()
	var pad_x := (rail_inv * pad.global_position).x
	_ok(absf(tray.pad_stand(null).origin.x - RobGyroTray.RAIL_CENTER.x) < 0.0001, "pusher/the NES-004 is centered on the offset rail")
	_ok(pad_x < -0.025, "pusher/the wider stock pad shifts toward red to line up its own buttons")
	var tip_a := rail_inv * (tray.pusher_tip("A") as Vector3)
	var tip_b := rail_inv * (tray.pusher_tip("B") as Vector3)
	_ok(absf(tip_a.x + tip_b.x) < 0.002 and absf(tip_a.x) < 0.0145 and absf(tip_b.x) < 0.0145,
		"pusher/A and B are either side of the rail's middle, within the spine's width", "A %.1f mm, B %.1f mm" % [tip_a.x * 1000.0, tip_b.x * 1000.0])
	# Blue's lever is on the rail's +X side and red's on -X, side by side: A before blue's, B before red's.
	var blue_x := (rail_inv * tray.anchor_global("CapBluePivot")).x
	var red_x := (rail_inv * tray.anchor_global("CapRedPivot")).x
	_ok(signf(tip_a.x) == signf(blue_x) and signf(tip_b.x) == signf(red_x), "pusher/A is on the blue cap's side and B on the red's (the levers do not cross)",
		"A %.1f, blue %.1f, B %.1f, red %.1f mm" % [tip_a.x * 1000.0, blue_x * 1000.0, tip_b.x * 1000.0, red_x * 1000.0])
	var seat_a := tray.anchor_global(RobGyroTray.BLUE_SEAT)
	tray._mask = 1 << ControllerBindings.JOYPAD_A
	_ok(tray.seat_xform(RobGyroTray.BLUE_SEAT).origin.y < seat_a.y - 0.002 and is_equal_approx(tray.seat_xform(RobGyroTray.RED_SEAT).origin.y, tray.anchor_global(RobGyroTray.RED_SEAT).y),
		"pusher/with A held it is the blue cap's seat that is down")
	tray._mask = 0
	for row: Array in [["A", "BtnA", 1 << ControllerBindings.JOYPAD_A], ["B", "BtnB", 1 << ControllerBindings.JOYPAD_B]]:
		var cap: MeshInstance3D = null
		for m: Node in pad.find_children("*", "MeshInstance3D", true, false):
			if String(m.name).begins_with(row[1]) and cap == null:
				cap = m
		_ok(cap != null, "pusher/the pad has its %s cap" % row[1], str(pad.find_children("Btn*", "", true, false).map(func(x: Node) -> String: return "%s:%s" % [x.name, x.get_class()])))
		if cap == null:
			continue
		var c := inv * (cap.global_transform * cap.get_aabb().get_center())
		var top := c.y + cap.get_aabb().size.y * 0.5
		var tip := inv * (tray.pusher_tip(row[0]) as Vector3)
		_ok(Vector2(tip.x - c.x, tip.z - c.z).length() < 0.0015, "pusher/the %s pusher is centred on the %s cap" % [row[0], row[0]],
			"%.1f mm off" % (Vector2(tip.x - c.x, tip.z - c.z).length() * 1000.0))
		_ok(absf(c.x + pad_x - (tip_a.x if row[0] == "A" else tip_b.x)) < 0.0001,
			"pusher/%s follows the fitted controller button spacing" % row[0])
		_ok(tip.y > top and tip.y - top < 0.0015, "pusher/at rest the %s pusher just clears its cap" % row[0], "%.2f mm" % ((tip.y - top) * 1000.0))
		var color := "Blue" if row[0] == "A" else "Red"
		var pin := tray.rig("Pin" + color + "Pivot")
		var cap_at := tray.anchor_local("Cap" + color + "Pivot").origin
		var lever := tray.rig("Lever" + color + "Pivot")
		var contact := lever.transform.affine_inverse() * cap_at
		_ok(pin.global_position.distance_to(tray.pusher_tip(row[0])) < 0.00001, "pusher/%s model tip at rest" % row[0])
		tray._show_caps(row[2])
		var drop := cap_at.y - (lever.transform * contact).y
		_ok(absf(drop - RobGyroTray.CAP_TRAVEL) < 0.00005, "pusher/%s lever follows the cap" % row[0])
		_ok(pin.global_position.distance_to(tray.pusher_tip(row[0])) < 0.00001, "pusher/%s model tip pressed" % row[0])
		var down := inv * (tray.pusher_tip(row[0]) as Vector3)
		_ok(top - down.y > 0.001, "pusher/with its cap down the %s pusher is into its cap" % row[0], "%.2f mm" % ((top - down.y) * 1000.0))
		tray._show_caps(0)


## Every piece's menu says what a hand does by letting go: put on R.O.B., off it.
func _group_menu() -> void:
	var rob := _robot()
	await _wait(3)
	var spinner := RobSets.make("rob_gyro_spinner", {}) as RobGyroSpinner
	_add(spinner, Vector3(0.4, 0, 0.4))
	await _wait(2)
	var rows: Array = spinner.options_choices()
	_ok(rows.size() >= 2 and rows[0]["caption"] == "R.O.B.", "menu/the spinner's menu has R.O.B. and Power rows")
	spinner.options_choose(0, 1)
	await _wait(2)
	_ok(spinner.mode == RobPiece.KEYED and spinner.host() == rob, "menu/On R.O.B. keys it into slot 1")
	spinner.options_choose(rows.size() - 1, 1)
	await _wait(2)
	_ok(spinner.switch_slider().value >= 0.5, "menu/Power On slides its switch on")
	spinner.options_choose(0, 0)
	await _wait(2)
	_ok(spinner.mode == RobPiece.FREE, "menu/Loose takes it off")
	var trays: Array = []
	for i in 2:
		var t := RobSets.make("rob_block_tray", {}) as RobBlockTray
		_add(t, Vector3(-0.3 + 0.1 * i, 0, 0.3))
		trays.append(t)
	await _wait(2)
	for t: RobBlockTray in trays:
		t.options_choose(0, 1)
	await _wait(2)
	_ok(trays[0].mode == RobPiece.KEYED and trays[1].mode == RobPiece.KEYED and trays[0].tray_slot != trays[1].tray_slot,
		"menu/two block trays put on from the menu take two different free slots")
	rob.options_choose(0, 1)
	await _wait(2)
	_ok(rob.is_switched_on(), "menu/R.O.B.'s Power On slides its switch on")
	rob.options_choose(0, 0)
	await _wait(2)
	_ok(not rob.is_switched_on(), "menu/and Off slides it off")


func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _clear() -> void:
	Engine.time_scale = 1.0
	for n: Node in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	_spawned.clear()
	await _wait(3)


func _add(n: Node3D, at := Vector3.ZERO) -> Node3D:
	add_child(n)
	n.add_to_group("spawned")
	n.global_position = at
	_spawned.append(n)
	return n


func _robot(at := Vector3.ZERO) -> NesRob:
	var rob := _add(ROB_SCENE.instantiate() as Node3D, at) as NesRob
	rob.freeze = true
	return rob


func _feed(dec: RobDecoder, bits: String, pad := 3) -> Array[int]:
	var out: Array[int] = []
	var values: Array[float] = []
	for i in pad:
		values.append(SCREEN)
	for c in bits:
		values.append(GREEN if c == "1" else 0.0)
	for i in pad:
		values.append(SCREEN)
	for v in values:
		var got := dec.feed(v)
		if got != RobDecoder.NONE:
			out.append(got)
	return out


# ── decode/ ────────────────────────────────────────────────────────────────────

func _group_decode() -> void:
	for bits: String in MEASURED:
		var dec := RobDecoder.new()
		var got := _feed(dec, bits)
		_eq(got, [MEASURED[bits]] as Array[int], "decode/%s reads as %s" % [bits, RobDecoder.command_name(MEASURED[bits])])
	# The two the games never sent us: the wiki's layout.
	for pair: Array in [[0b1001, RobDecoder.LED_ON], [0b0001, RobDecoder.RESET]]:
		var n: int = pair[0]
		var bits := "000101%d1%d1%d1%d" % [(n >> 3) & 1, (n >> 2) & 1, (n >> 1) & 1, n & 1]
		_eq(_feed(RobDecoder.new(), bits), [pair[1]] as Array[int], "decode/%s reads as %s (nesdev, unmeasured)" % [bits, RobDecoder.command_name(pair[1])])
	# Two commands back to back each read once.
	var dec := RobDecoder.new()
	var both := _feed(dec, "0001010111011" + "0001011101010")
	_eq(both, [RobDecoder.UP2, RobDecoder.RIGHT] as Array[int], "decode/two frames back to back read as two commands")
	# The TEST aiming stream: black and a dim 0.13, alternating (Gyromite's TEST).
	dec = RobDecoder.new()
	for i in 40:
		dec.feed(0.13 if i % 2 == 0 else 0.0)
	_ok(dec.is_aim_stream(), "decode/the TEST stream (0.13 / black, every frame) is the aiming signal")
	var cmds := 0
	dec = RobDecoder.new()
	for i in 200:
		if dec.feed(0.13 if i % 2 == 0 else 0.0) != RobDecoder.NONE:
			cmds += 1
	_eq(cmds, 0, "decode/and it is no command")
	# Game screens (Gyromite's playfield measured 0.16-0.26) never read as a command.
	dec = RobDecoder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	cmds = 0
	for i in 5000:
		if dec.feed(rng.randf_range(0.16, 0.26)) != RobDecoder.NONE:
			cmds += 1
	_eq(cmds, 0, "decode/5000 frames of game screen read as nothing")
	_ok(not dec.is_aim_stream(), "decode/and are no aiming stream")
	# A frame broken off half way is nothing.
	_eq(_feed(RobDecoder.new(), "0001010"), [] as Array[int], "decode/half a frame is nothing")
	# A wrong fixed bit is nothing (the 1 at bit 8 a 0).
	_eq(_feed(RobDecoder.new(), "0001010011011"), [] as Array[int], "decode/a frame with a fixed bit wrong is nothing")
	# Unread frames hold the last bit: a hardware frame (-1) mid-command.
	dec = RobDecoder.new()
	var vals: Array[float] = [SCREEN, 0.0, 0.0, 0.0, GREEN, 0.0, GREEN, -1.0]
	var got_any := false
	for v in vals:
		got_any = got_any or dec.feed(v) != RobDecoder.NONE
	_ok(not got_any, "decode/an unread frame is not taken as a black one")


# ── drive/ ─────────────────────────────────────────────────────────────────────

func _run(drive: RobDrive, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		drive.step(1.0 / 60.0)
		t += 1.0 / 60.0


func _group_drive() -> void:
	var d := RobDrive.new()
	d.set_pose(3, 4, false, true)
	d.command(RobDecoder.LEFT)
	_ok(d.queued() == 0, "drive/unpowered, a command is ignored")
	d.power_on()
	_run(d, 2.0)
	_eq(d.turn_index, 0, "drive/power-on seeks the rightmost stop first")
	_run(d, 20.0)
	_ok(d.is_idle(), "drive/and the routine finishes")
	_eq([d.turn_index, d.lift_index, d.arms_open, d.led_on], [RobDrive.CENTER, 0, true, false],
		"drive/home: the middle, the top, arms open, LED off")
	_ok(is_equal_approx(d.turn_deg, 0.0) and is_equal_approx(d.lift_drop, 0.0), "drive/and the motors are there")
	d.command(RobDecoder.LEFT)
	d.command(RobDecoder.LEFT)
	d.command(RobDecoder.LEFT)
	_run(d, 10.0)
	_eq(d.turn_index, 4, "drive/LEFT steps toward slot 1 and stops at the end")
	_ok(is_equal_approx(d.turn_deg, 124.7), "drive/124.7 degrees, toward +X")
	d.command(RobDecoder.RIGHT)
	_run(d, 5.0)
	_eq(d.turn_index, 3, "drive/RIGHT steps back")
	d.command(RobDecoder.DOWN2)
	d.command(RobDecoder.DOWN2)
	d.command(RobDecoder.DOWN2)
	_run(d, 10.0)
	_eq(d.lift_index, 5, "drive/DOWN 2 x3 stops at the bottom stop")
	_ok(is_equal_approx(d.lift_drop, 0.070), "drive/70 mm down")
	d.command(RobDecoder.UP1)
	_run(d, 3.0)
	_eq(d.lift_index, 4, "drive/UP 1 one stop")
	d.arm_stop_deg = 8.0
	d.command(RobDecoder.CLOSE)
	_run(d, 3.0)
	_ok(not d.arms_open and is_equal_approx(d.arm_deg, 8.0), "drive/CLOSE stops at the hands' stop (8)")
	d.command(RobDecoder.OPEN)
	_run(d, 3.0)
	_ok(is_equal_approx(d.arm_deg, RobDrive.ARM_OPEN_DEG), "drive/OPEN to 13.5")
	d.command(RobDecoder.LED_ON)
	_run(d, 0.1)
	_ok(d.led_on, "drive/LED on")
	# One turn step takes its time.
	d.command(RobDecoder.RIGHT)
	_run(d, 0.5)
	_ok(not d.is_idle(), "drive/a turn step is not instant")
	for i in RobDrive.QUEUE_MAX + 4:
		d.command(RobDecoder.LEFT)
	_ok(d.queued() <= RobDrive.QUEUE_MAX, "drive/the queue holds at most %d" % RobDrive.QUEUE_MAX)
	d.power_off()
	_eq(d.queued(), 0, "drive/off forgets the queue")
	_ok(not d.led_on, "drive/and the LED goes out")
	_ok(not d.step(0.1), "drive/and nothing moves")


# ── rig/ ───────────────────────────────────────────────────────────────────────

func _group_rig() -> void:
	var rob := _robot()
	await _wait(2)
	var missing: Array[String] = []
	for row: Array in RobGeometry.ROB:
		if rob.rig(str(row[0])) == null:
			missing.append(str(row[0]))
	_eq(missing, [] as Array[String], "rig/the stand-in has every node of the model")
	for row: Array in RobGeometry.ROB:
		var n := rob.rig(str(row[0]))
		if n != null and str(row[1]) != "" and str(row[0]) != "HeadPivot" and n.get_parent() != rob.rig(str(row[1])):
			missing.append(str(row[0]))
	_eq(missing, [] as Array[String], "rig/each under the model's parent")
	# The head is on the fixed centre shaft (US 4,729,563): the robot's own, not the
	# turntable's, where the model has it.
	_ok(rob.rig("HeadPivot").get_parent() == rob, "rig/the head is on the robot, not the turntable")
	var hand := rob.rig("HandLPivot")
	var before := hand.global_basis
	rob.drive.set_pose(2, 0, true, false)
	rob._apply_pose()
	var after := hand.global_basis
	_ok(before.x.is_equal_approx(after.x) and before.z.is_equal_approx(after.z), "rig/opening the arms keeps the hand's heading (parallelogram)")
	_ok(hand.global_position.x > 0.027 + 0.005, "rig/and moves the left hand out (+X)")
	rob.drive.set_pose(2, 0, false, false)
	rob._apply_pose()
	var gap := rob.grip_anchor("l").global_position.x - rob.grip_anchor("r").global_position.x
	_ok(absf(gap - 0.0051) < 0.0002, "rig/closed, the hands' faces are 5.1 mm apart", "%.2f mm" % (gap * 1000.0))
	var eyes := rob.rig("EyesAnchor").global_transform
	var hand_at := rob.grip_anchor("l").global_position
	rob.drive.set_pose(4, 0, false, false)
	rob._apply_pose()
	_ok(rob.grip_anchor("l").global_position.x > hand_at.x + 0.05, "rig/turning left (+) swings the arms toward +X")
	_ok(rob.rig("EyesAnchor").global_transform.is_equal_approx(eyes), "rig/and the head keeps looking where it did")
	rob.drive.set_pose(2, 5, false, false)
	rob._apply_pose()
	_ok(absf(rob.rig("LiftPivot").global_position.y - (0.1466 - 0.070)) < 0.0005, "rig/the bottom stop is 70 mm down")
	_ok(rob.rig("HeadPivot").global_position.y > 0.19, "rig/and the head stays on the spine")
	# The head tilts by hand, 22.5 degrees either way (a VRHinge on the trigger).
	var tilt := rob.rig("HeadPivot").get_node_or_null("TiltGrab") as VRHinge
	_ok(tilt != null and tilt.target == rob.rig("HeadPivot") and is_equal_approx(tilt.min_deg, -22.5)
		and is_equal_approx(tilt.max_deg, 22.5), "rig/the head's tilt is a hinge, 22.5 degrees each way")
	if tilt != null:
		tilt.set_rotation_deg_no_signal(22.5)
		var look := rob.rig("EyesAnchor").global_basis.z.normalized()
		_ok(absf(rad_to_deg(asin(-look.y)) - 22.5) < 0.5, "rig/tilted 22.5, the eyes look 22.5 down", "%.1f" % rad_to_deg(asin(-look.y)))
		tilt.set_rotation_deg_no_signal(-22.5)
		look = rob.rig("EyesAnchor").global_basis.z.normalized()
		_ok(look.y > 0.35, "rig/tilted the other way, they look up")
		tilt.set_rotation_deg_no_signal(0.0)


# ── reach/ ─────────────────────────────────────────────────────────────────────

## Where the closed hands of `rob`, wearing `hands`, hold a piece's GripAnchor at
## turn stop t and lift stop l.
func _hold_at(rob: NesRob, hands: Array, t: int, l: int) -> Vector3:
	var hand := hands[0] as RobHandAttachment
	rob.drive.arm_stop_deg = NesRob.BLOCK_GRIP_DEG if hand.kind == "block" else hand.arm_stop_deg()
	rob.drive.set_pose(t, l, false, false)
	rob._apply_pose()
	var mid := Vector3.ZERO
	for h: RobHandAttachment in hands:
		var claw := "ClawAnchor" if h.kind == "gyro" else "PadAnchor"
		mid += (h.target_xform() * h.anchor_local(claw)).origin
	return mid * 0.5


## The (turn, lift) whose hold is nearest `p`: [t, l, across, updown].
func _best_stop(rob: NesRob, hands: Array, p: Vector3) -> Array:
	var best := [-1, -1, INF, INF]
	for t in RobDrive.TURN_STOPS_DEG.size():
		for l in RobDrive.LIFT_STOPS:
			var h := _hold_at(rob, hands, t, l)
			var across := Vector2(h.x - p.x, h.z - p.z).length()
			var updown := absf(h.y - p.y)
			if across + updown < float(best[2]) + float(best[3]):
				best = [t, l, across, updown]
	return best


func _group_reach() -> void:
	var rob := _robot()
	await _wait(2)
	var gyro_set := RobSets.spawn("rob_gyro_set", self, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.3)))
	for p: Node in gyro_set:
		_spawned.append(p)
	await _wait(3)
	var hands: Array = []
	for p: RobPiece in gyro_set:
		if p is RobHandAttachment:
			hands.append(p)
	_eq(hands.size(), 2, "reach/the gyro hands are on")
	var gyro_grip := RobPrim.rest_xform(RobGeometry.PARTS["gyro"], "GripAnchor").origin
	for p: RobPiece in gyro_set:
		for seat: String in p.seat_names():
			var at := p.anchor_global(seat) + gyro_grip
			var b := _best_stop(rob, hands, at)
			_ok(float(b[2]) < 0.0001 and float(b[3]) <= NesRob.GRIP_UPDOWN,
				"reach/a gyro on %s %s is under the hands at turn %d lift %d" % [p.save_type(), seat, b[0], b[1]],
				"%.1f mm across, %.1f up/down" % [float(b[2]) * 1000.0, float(b[3]) * 1000.0])
	for p: Node in gyro_set:
		p.queue_free()
	_spawned.clear()
	_spawned.append(rob)
	await _wait(3)
	var block_set := RobSets.spawn("rob_block_set", self, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.3)))
	for p: Node in block_set:
		_spawned.append(p)
	await _wait(3)
	hands.clear()
	for p: RobPiece in block_set:
		if p is RobHandAttachment:
			hands.append(p)
	var block_grip := RobPrim.rest_xform(RobGeometry.PARTS["block"], "GripAnchor").origin
	for p: RobPiece in block_set:
		if p is RobBlockTray:
			var at := p.anchor_global("BlockSeatAnchor") + block_grip
			var b := _best_stop(rob, hands, at)
			_ok(float(b[2]) < 0.0001 and float(b[3]) <= NesRob.GRIP_UPDOWN,
				"reach/a lone block on tray %d is under the hands at turn %d lift %d" % [(p as RobBlockTray).tray_slot, b[0], b[1]],
				"%.1f mm across, %.1f up/down" % [float(b[2]) * 1000.0, float(b[3]) * 1000.0])


# ── debug/ ─────────────────────────────────────────────────────────────────────

## The label rows of one section of `rob.debug_state()`, as {label: value}.
func _debug_section(rob: NesRob, title: String) -> Dictionary:
	for sec: Array in rob.debug_state():
		if sec[0] == title:
			var out := {}
			for row: Array in sec[1]:
				out[str(row[0])] = str(row[1])
			return out
	return {}


## Press the Debug tab's button `item` of row `row` and let the drive finish.
func _press(rob: NesRob, row: int, item: int) -> bool:
	var taken := rob.debug_act(row, item)
	for i in 3000:
		await get_tree().physics_frame
		if rob.drive.is_idle():
			break
	return taken


func _group_debug() -> void:
	var rob := _robot()
	await _wait(3)
	var acts: Array = rob.debug_actions()
	_ok(acts.size() == 4 and acts[0]["items"] == ["Left", "Right"], "debug/four rows of buttons, Turn first")
	_ok(str(acts[0].get("note", "")).contains("Switched off"), "debug/switched off, the tab says the buttons do nothing")
	_ok(not await _press(rob, 0, 0) and rob.drive.queued() == 0, "debug/off, Left is refused and nothing queues")
	_ok(_debug_section(rob, "R.O.B.").get("Power") == "switched off", "debug/Power says switched off")
	rob.options_choose(0, 1)
	await _wait(2)
	for i in 3000:
		await get_tree().physics_frame
		if rob.drive.is_idle():
			break
	_ok(rob.is_running() and rob.drive.turn_index == RobDrive.CENTER, "debug/on, it has gone home to the middle")
	_ok(not rob.debug_actions()[0].has("note"), "debug/on, the note is gone")
	_ok(await _press(rob, 0, 0) and rob.drive.turn_index == RobDrive.CENTER + 1, "debug/Left turns it one stop left")
	_ok(await _press(rob, 0, 1) and rob.drive.turn_index == RobDrive.CENTER, "debug/Right turns it back")
	await _press(rob, 1, 2)
	_ok(rob.drive.lift_index == 1, "debug/Down 1 lowers the shoulders a stop")
	await _press(rob, 1, 3)
	_ok(rob.drive.lift_index == 3, "debug/Down 2 lowers them two more")
	await _press(rob, 1, 0)
	_ok(rob.drive.lift_index == 1, "debug/Up 2 raises them two")
	await _press(rob, 1, 1)
	_ok(rob.drive.lift_index == 0, "debug/Up 1 raises them to the top")
	await _press(rob, 2, 1)
	_ok(not rob.drive.arms_open, "debug/Close closes the arms")
	_ok(_debug_section(rob, "Motors").get("Arms", "").begins_with("closed"), "debug/Motors says closed")
	await _press(rob, 2, 0)
	_ok(rob.drive.arms_open, "debug/Open opens them")
	await _press(rob, 3, 0)
	_ok(rob.drive.led_on and _debug_section(rob, "Motors").get("LED") == "on", "debug/LED on lights it")
	await _press(rob, 0, 0)
	await _press(rob, 3, 1)
	_ok(not rob.drive.led_on and rob.drive.turn_index == RobDrive.CENTER, "debug/Reset puts the LED out and goes home")
	_ok(not rob.debug_act(9, 0) and not rob.debug_act(0, 9), "debug/a button that is not there does nothing")
	# What it sees.
	_ok(_debug_section(rob, "Sight").get("Sees") == "no set", "debug/no set in the room: Sees no set")
	_ok(_debug_section(rob, "Sets in the room").has("(none)"), "debug/and the room's sets say there are none")
	var tv := TV_SCENE.instantiate() as RetroTV
	add_child(tv)
	_spawned.append(tv)
	tv.freeze = true
	await _wait(3)
	var eyes_node := rob.rig("EyesAnchor")
	var c := eyes_node.global_position + Vector3(0, 0, 1.2)
	tv.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(c.x, 0, c.z))
	tv.global_position.y += eyes_node.global_position.y - RobEye.screen_center(tv).y
	tv.set_power(true)
	await _wait(NesRob.LOOK_TICKS + 3)
	var label := NesRob._tv_label(tv)
	_ok(rob.watched_tv() == tv and _debug_section(rob, "Sight").get("Sees") == label,
		"debug/a set on and ahead: Sees names it", str(_debug_section(rob, "Sight")))
	_ok(_debug_section(rob, "Sight").has("Input"), "debug/and says which of its inputs it is on")
	_ok(str(_debug_section(rob, "Sets in the room").get(label, "")).begins_with("SEEN"),
		"debug/the room's sets mark it SEEN", str(_debug_section(rob, "Sets in the room")))
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 1.0, 0.05)
	shape.shape = box
	wall.add_child(shape)
	add_child(wall)
	_spawned.append(wall)
	wall.global_position = eyes_node.global_position + Vector3(0, 0, 0.6)
	await _wait(NesRob.LOOK_TICKS + 3)
	_ok(_debug_section(rob, "Sight").get("Sees") == "no set", "debug/a wall between: Sees no set")
	_ok(str(_debug_section(rob, "Sets in the room").get(label, "")).begins_with("blocked"),
		"debug/and the set is listed as blocked", str(_debug_section(rob, "Sets in the room")))
	wall.queue_free()
	tv.set_power(false)
	await _wait(NesRob.LOOK_TICKS + 3)
	_ok(str(_debug_section(rob, "Sets in the room").get(label, "")).begins_with("off"),
		"debug/the set switched off is listed as off")
	# The real menu: R.O.B.'s offers the tab, and a press reaches the robot.
	ObjectOptionsPanel.toggle_for(rob, null)
	await _wait(6)
	var panel := rob.get_node_or_null(ObjectOptionsPanel.NODE_NAME) as ObjectOptionsPanel
	var vp: SubViewport = panel._ui_viewport() if panel != null else null
	var ui := vp.get_child(0) as ObjectOptions2D if vp != null and vp.get_child_count() > 0 else null
	_ok(ui != null and ui._tab_bar.visible, "debug/R.O.B.'s menu offers the Debug tab")
	if ui == null:
		return
	ui.show_debug_tab(true)
	await _wait(6)
	_ok(ui._debug_tab.button_pressed and not ui._options_tab.button_pressed, "debug/only the Debug tab's button is down")
	_ok(ui.debug_rows().values.size() > 10, "debug/shown, the tab lists the robot's facts",
		str(ui.debug_rows().values.size()))
	ui.debug_action.emit(0, 0)
	for i in 3000:
		await get_tree().physics_frame
		if rob.drive.is_idle():
			break
	_ok(rob.drive.turn_index == RobDrive.CENTER + 1, "debug/the menu's Left button turns the robot")
	panel.hide_panel()
	# A thing with no Debug tab keeps the plain menu.
	var tray := RobSets.make("rob_block_tray", {}) as RobBlockTray
	_add(tray, Vector3(0.5, 0, 0.5))
	await _wait(2)
	ObjectOptionsPanel.toggle_for(tray, null)
	await _wait(6)
	var tpanel := tray.get_node_or_null(ObjectOptionsPanel.NODE_NAME) as ObjectOptionsPanel
	var tvp: SubViewport = tpanel._ui_viewport() if tpanel != null else null
	var tui := tvp.get_child(0) as ObjectOptions2D if tvp != null and tvp.get_child_count() > 0 else null
	_ok(tui != null and not tui._tab_bar.visible, "debug/a block tray's menu has no Debug tab")
	if tpanel != null:
		tpanel.hide_panel()


# ── eye/ ───────────────────────────────────────────────────────────────────────

func _group_eye() -> void:
	var eyes := Transform3D(Basis.IDENTITY, Vector3.ZERO)   # looking +Z
	_ok(RobEye.in_view(eyes, Vector3(0, 0, 1.5), Vector3(0, 0, -1)), "eye/a screen ahead, facing back, is seen")
	_ok(not RobEye.in_view(eyes, Vector3(0, 0, 1.5), Vector3(0, 0, 1)), "eye/its back is not")
	_ok(not RobEye.in_view(eyes, Vector3(1.0, 0, 1.5), Vector3(0, 0, -1)), "eye/one 34 degrees off is not")
	_ok(RobEye.in_view(eyes, Vector3(0.3, 0, 1.5), Vector3(0, 0, -1)), "eye/one 11 degrees off is")
	_ok(not RobEye.in_view(eyes, Vector3(0, 0, 3.5), Vector3(0, 0, -1)), "eye/one past the reach is not")
	# A real set, in front of a robot.
	var rob := _robot()
	var tv := TV_SCENE.instantiate() as RetroTV
	add_child(tv)
	_spawned.append(tv)
	tv.freeze = true
	await _wait(3)
	var eyes_node := rob.rig("EyesAnchor")
	var c := eyes_node.global_position + Vector3(0, 0, 1.2)
	tv.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(c.x, 0, c.z))
	var sc := RobEye.screen_center(tv)
	tv.global_position.y += eyes_node.global_position.y - sc.y
	await _wait(3)
	tv.set_power(false)
	await _wait(2)
	_ok(RobEye.pick_tv(eyes_node, rob) == null, "eye/a set switched off is not seen")
	tv.set_power(true)
	await _wait(2)
	_ok(tv.is_on(), "eye/the set is on")
	_ok(RobEye.pick_tv(eyes_node, rob) == tv, "eye/on and ahead, it is the set the robot sees")
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 1.0, 0.05)
	shape.shape = box
	wall.add_child(shape)
	add_child(wall)
	_spawned.append(wall)
	wall.global_position = eyes_node.global_position + Vector3(0, 0, 0.6)
	await _wait(3)
	_ok(RobEye.pick_tv(eyes_node, rob) == null, "eye/a wall between hides it")
	wall.queue_free()
	await _wait(2)
	# The body turned to slot 5: the head stays on its fixed shaft, still on the set.
	rob.drive.set_pose(0, 0, true, false)
	rob._apply_pose()
	_ok(RobEye.pick_tv(eyes_node, rob) == tv, "eye/the body turned to slot 5, the head still sees the set")
	# Its head tilted right down, or the whole robot stood side on: not.
	rob.rig("HeadPivot").rotation = Vector3(deg_to_rad(22.5), 0, 0)
	_ok(RobEye.pick_tv(eyes_node, rob) == null, "eye/its head tilted 22.5 down, it does not")
	rob.rig("HeadPivot").rotation = Vector3.ZERO
	rob.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), rob.global_position)
	_ok(RobEye.pick_tv(eyes_node, rob) == null, "eye/the robot stood side on to the set, it does not")


# ── grip/ ──────────────────────────────────────────────────────────────────────

func _cmd(rob: NesRob, cmds: Array) -> void:
	for c: int in cmds:
		rob.drive.command(c)
	for i in 3000:
		await get_tree().physics_frame
		if rob.drive.is_idle():
			break
	await _wait(4)


func _group_grip() -> void:
	var rob := _robot()
	await _wait(2)
	var nes := SYSTEM_SCENE.instantiate() as RetroSystem
	nes.systemid = "nes"
	_add(nes, Vector3(0.6, 0, 0))
	nes.freeze = true
	var pad := _add(NES_PAD_SCENE.instantiate() as Node3D, Vector3(0.6, 0.1, 0.4)) as AnimatedController
	pad.freeze = true
	await _wait(8)
	nes.restore_controller_plug(1, pad.call("get_plug"))
	await _wait(8)
	var tap := PortTap.new()
	add_child(tap)
	_spawned.append(tap)
	nes.set_input_filter(1, tap)
	var gyro_set := RobSets.spawn("rob_gyro_set", self, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.3)))
	var tray: RobGyroTray = null
	var spinner: RobGyroSpinner = null
	var holder: RobGyroHolder = null
	for p: RobPiece in gyro_set:
		_spawned.append(p)
		if p is RobGyroTray: tray = p
		if p is RobGyroSpinner: spinner = p
		if p is RobGyroHolder: holder = p
	await _wait(4)
	_ok(tray.mode == RobPiece.KEYED and spinner.mode == RobPiece.KEYED and holder.mode == RobPiece.KEYED,
		"grip/the set's tray, spinner and holder key into the robot")
	var gyro := holder.occupant("GyroSeat4Anchor") as RobGyro
	_ok(gyro != null and holder.occupant("GyroSeat5Anchor") != null, "grip/both gyros parked in the holder")
	_eq(rob.hand_kind(), "gyro", "grip/the gyro hands are on")
	tray.stand_pad(pad)
	await _wait(4)
	_ok(tray.standing_pad() == pad, "grip/the pad stands in the tray")
	_eq(tap.last_btn & ((1 << ControllerBindings.JOYPAD_A) | (1 << ControllerBindings.JOYPAD_B)), 0, "grip/nothing pressed yet")
	spinner.switch_slider().set_value(1.0)
	Engine.time_scale = 6.0
	rob.switch_slider().set_value(1.0)
	await _wait(4)
	_ok(rob.is_running(), "grip/the robot is switched on")
	await _cmd(rob, [])
	# To slot 4, down to the holder's cups, close: the gyro comes up with the hands.
	var parked := gyro.global_position
	await _cmd(rob, [RobDecoder.RIGHT, RobDecoder.DOWN2, RobDecoder.DOWN2, RobDecoder.CLOSE])
	var shift := gyro.global_position - parked
	_ok(Vector2(shift.x, shift.z).length() < 0.0001, "grip/taking a seated gyro does not move it forward")
	_ok(rob.held_piece() == gyro, "grip/closing at slot 4, lift 4 takes the gyro out of its cup",
		"held %s" % (rob.held_piece().name if rob.held_piece() else "nothing"))
	await _cmd(rob, [RobDecoder.UP2, RobDecoder.UP2])
	_ok(gyro.global_position.y > holder.anchor_global("GyroSeat4Anchor").y + 0.04, "grip/and rises with them")
	# To slot 1, down one, open: it stands on the spinner and spins up.
	await _cmd(rob, [RobDecoder.LEFT, RobDecoder.LEFT, RobDecoder.LEFT, RobDecoder.DOWN1, RobDecoder.OPEN])
	_ok(gyro.mode == RobPiece.SEATED and gyro.host() == spinner, "grip/opened over the spinner, the gyro stands on it",
		"%s on %s" % [RobPiece.MODE_NAMES[gyro.mode], gyro.host().name if gyro.host() else "-"])
	await _wait(60)
	_ok(gyro.is_spinning(), "grip/and the spinner spins it up", "%.0f rpm" % gyro.rpm)
	# Take it again, up, to slot 2 and down to the red cap.
	await _cmd(rob, [RobDecoder.CLOSE, RobDecoder.UP1, RobDecoder.RIGHT, RobDecoder.DOWN2, RobDecoder.DOWN2, RobDecoder.DOWN1, RobDecoder.OPEN])
	_ok(gyro.mode == RobPiece.SEATED and gyro.host() == tray and gyro.host_anchor() == RobGyroTray.RED_SEAT,
		"grip/set down at slot 2, lift 5, it stands on the red cap",
		"%s on %s %s" % [RobPiece.MODE_NAMES[gyro.mode], gyro.host().name if gyro.host() else "-", gyro.host_anchor()])
	await _wait(6)
	var cap_rest := tray.anchor_global("CapRedPivot")
	var cap_now := tray.rig("CapRedPivot").global_position
	_ok(absf((cap_rest.y - cap_now.y) - RobGyroTray.CAP_TRAVEL) < 0.0002, "grip/the red cap is down %.1f mm under the gyro" % (RobGyroTray.CAP_TRAVEL * 1000.0),
		"%.2f mm" % ((cap_rest.y - cap_now.y) * 1000.0))
	_ok(absf(gyro.global_position.y - cap_now.y) < 0.0002, "grip/and the gyro has gone down with it",
		"%.2f mm over the cap" % ((gyro.global_position.y - cap_now.y) * 1000.0))
	_ok(absf(tray.rig("CapBluePivot").global_position.y - tray.anchor_global("CapBluePivot").y) < 0.0002, "grip/the blue cap, with nothing on it, is up")
	_ok(pad.external_buttons() & (1 << ControllerBindings.JOYPAD_B) != 0, "grip/the red cap holds the pad's B down (the game: A moves the blue gates)")
	_ok(tap.last_btn >= 0 and tap.last_btn & (1 << ControllerBindings.JOYPAD_B) != 0,
		"grip/and B reaches the pad's port (port 2)", "btn %d" % tap.last_btn)
	_eq(tap.last_btn & (1 << ControllerBindings.JOYPAD_A), 0, "grip/A is not pressed")
	# Slowed below what stands on a cap, it falls off and A comes up.
	gyro.rpm = RobGyro.STAND_RPM - 1.0
	await _wait(6)
	_eq(gyro.mode, RobPiece.FREE, "grip/too slow, the gyro falls off the cap")
	_eq(tap.last_btn & (1 << ControllerBindings.JOYPAD_B), 0, "grip/and B lets go")
	Engine.time_scale = 1.0
	# Bare hands close on a gyro and take nothing.
	for p: RobPiece in gyro_set:
		if p is RobHandAttachment:
			p.call("_set_free", false)
	await _wait(2)
	_eq(rob.hand_kind(), "", "grip/hands off, the robot is bare")
	var other := holder.occupant("GyroSeat5Anchor")
	# To slot 5 over the top, then down onto the second gyro's cup (turned in at the
	# gyro's height, a hand sweeps it out of its cup: knock/).
	await _cmd(rob, [RobDecoder.UP2, RobDecoder.UP2, RobDecoder.UP1, RobDecoder.RIGHT, RobDecoder.RIGHT, RobDecoder.RIGHT,
		RobDecoder.DOWN2, RobDecoder.DOWN2, RobDecoder.CLOSE])
	_ok(rob.held_piece() == null and other != null and other.mode == RobPiece.SEATED, "grip/bare hands take nothing")


# ── fall/ ──────────────────────────────────────────────────────────────────────

## Let go over a cup from above, a gyro falls into it; lowered past a cup, it rests
## on it. The spinner's cup is at lift stop 1: opened at the top stop (16.5 mm over
## it) the gyro was left loose and stood on the motor box, the spindle through it.
func _group_fall() -> void:
	_floor()
	var rob := _robot()
	await _wait(2)
	var gyro_set := RobSets.spawn("rob_gyro_set", self, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.3)))
	var spinner: RobGyroSpinner = null
	var holder: RobGyroHolder = null
	for p: RobPiece in gyro_set:
		_spawned.append(p)
		if p is RobGyroSpinner: spinner = p
		if p is RobGyroHolder: holder = p
	await _wait(4)
	var gyro := holder.occupant("GyroSeat4Anchor") as RobGyro
	spinner.switch_slider().set_value(1.0)
	Engine.time_scale = 6.0
	rob.switch_slider().set_value(1.0)
	await _wait(4)
	await _cmd(rob, [])
	# As it was played: taken at the holder, up to the top, round to the spinner, open.
	await _cmd(rob, [RobDecoder.RIGHT, RobDecoder.DOWN2, RobDecoder.DOWN2, RobDecoder.CLOSE])
	await _cmd(rob, [RobDecoder.UP2, RobDecoder.UP2])
	await _cmd(rob, [RobDecoder.LEFT, RobDecoder.LEFT, RobDecoder.LEFT])
	var cup := spinner.anchor_global("GyroSeatAnchor")
	var over := gyro.global_position - cup
	_ok(rob.held_piece() == gyro and over.y > RobPiece.ROB_SEAT_REACH and Vector2(over.x, over.z).length() < 0.005,
		"fall/held over the spinner at the top stop, the gyro is further over the cup than the robot sets down from",
		"%.1f mm over" % ((gyro.global_position.y - cup.y) * 1000.0))
	rob.drive.command(RobDecoder.OPEN)
	var lowest := INF
	for i in 240:
		await get_tree().physics_frame
		if rob.held_piece() == null:
			lowest = minf(lowest, gyro.global_position.y)
	_ok(gyro.mode == RobPiece.SEATED and gyro.host() == spinner, "fall/opened there, the gyro falls into the spinner's cup",
		"%s, %.1f mm from the cup" % [RobPiece.MODE_NAMES[gyro.mode], gyro.global_position.distance_to(cup) * 1000.0])
	_ok(lowest > cup.y - 0.002, "fall/and never goes down through it", "lowest %.1f mm under the cup" % ((cup.y - lowest) * 1000.0))
	await _wait(120)
	_ok(gyro.is_spinning(), "fall/there the spinner spins it up", "%.0f rpm" % gyro.rpm)
	# Spinning now, taken up to the top and let go again: back into the cup, not
	# stood in the air nor on the box.
	# Closed where they are, a stop over it, the claws take nothing and do not knock it off.
	await _cmd(rob, [RobDecoder.CLOSE])
	_ok(rob.held_piece() == null and gyro.mode == RobPiece.SEATED and gyro.host() == spinner,
		"fall/closed a stop over the gyro, the claws take nothing and leave it on the spinner (they knocked it off)", RobPiece.MODE_NAMES[gyro.mode])
	await _cmd(rob, [RobDecoder.OPEN])
	# Two stops down is 11.5 mm under where the gyro is held: the hands come down on
	# its disc and stop there (they went on into it).
	await _cmd(rob, [RobDecoder.DOWN2])
	var hands_y := rob.hold_xform().origin.y
	_ok(rob.drive.lift_index == 2 and absf(hands_y - (cup.y + RobGyro.CLAW_FLOOR)) < 0.0008,
		"fall/sent two stops down over it, the hands stop on the gyro's disc", "%.1f mm over its point, lift %d" % [(hands_y - cup.y) * 1000.0, rob.drive.lift_index])
	await _cmd(rob, [RobDecoder.CLOSE])
	_ok(rob.held_piece() == gyro and gyro.is_spinning() and absf(gyro.global_position.y - cup.y) < 0.0005,
		"fall/there the claws close round its tube and take it, still on the cup",
		"held %s, %.1f mm from the cup's height" % [rob.held_piece() != null, (gyro.global_position.y - cup.y) * 1000.0])
	await _cmd(rob, [RobDecoder.UP2])
	_ok(rob.held_piece() == gyro and gyro.global_position.y - cup.y > RobPiece.ROB_SEAT_REACH, "fall/and lifted to the top it comes up with them",
		"%.1f mm over" % ((gyro.global_position.y - cup.y) * 1000.0))
	rob.drive.command(RobDecoder.OPEN)
	lowest = INF
	var stood := false
	for i in 240:
		await get_tree().physics_frame
		if rob.held_piece() == null:
			lowest = minf(lowest, gyro.global_position.y)
			stood = stood or gyro.is_standing()
	_ok(gyro.mode == RobPiece.SEATED and gyro.host() == spinner and not stood and lowest > cup.y - 0.002,
		"fall/a spinning gyro let go at the top falls into the cup too (it was stood on the motor box)",
		"%s, stood %s, lowest %.1f mm under" % [RobPiece.MODE_NAMES[gyro.mode], stood, (cup.y - lowest) * 1000.0])
	# Lowered past the cup (stop 3 is 25 mm under it): it rests on the cup, and goes in.
	await _cmd(rob, [RobDecoder.DOWN1, RobDecoder.CLOSE, RobDecoder.UP1])
	await _cmd(rob, [RobDecoder.DOWN2, RobDecoder.DOWN1])
	_ok(rob.held_piece() == gyro and absf(gyro.global_position.y - cup.y) < 0.0005,
		"fall/lowered past the cup, the gyro rests on it while the hands go on down",
		"%.1f mm from the cup's height, lift %d" % [(gyro.global_position.y - cup.y) * 1000.0, rob.drive.lift_index])
	_ok(absf(rob.hold_xform().origin.y - (cup.y + RobGyro.CLAW_FLOOR)) < 0.0008, "fall/and the hands stop on its disc, not in it",
		"%.1f mm over its point" % ((rob.hold_xform().origin.y - cup.y) * 1000.0))
	await _cmd(rob, [RobDecoder.OPEN])
	_ok(gyro.mode == RobPiece.SEATED and gyro.host() == spinner, "fall/and opened there it is on the spinner")
	# Lifted again it comes up with the hands.
	await _cmd(rob, [RobDecoder.UP1, RobDecoder.CLOSE, RobDecoder.UP2])
	_ok(rob.held_piece() == gyro and gyro.global_position.y > cup.y + 0.01, "fall/taken from below the cup and lifted, it comes up with the hands",
		"%.1f mm over" % ((gyro.global_position.y - cup.y) * 1000.0))
	await _cmd(rob, [RobDecoder.DOWN1, RobDecoder.OPEN])
	_ok(gyro.mode == RobPiece.SEATED and gyro.host() == spinner, "fall/set down at stop 1, it is on the spinner as before")
	# The open hands turned away at the top stop clear the gyro standing on the
	# spinner (they clipped its top pin and knocked it off). It also takes them out of
	# the way: open round the cup, a falling disc lands on them.
	await _cmd(rob, [RobDecoder.UP1, RobDecoder.RIGHT, RobDecoder.RIGHT])
	_ok(gyro.mode == RobPiece.SEATED and gyro.host() == spinner, "fall/the hands turned away at the top stop leave the gyro on the spinner",
		RobPiece.MODE_NAMES[gyro.mode])
	await _cmd(rob, [RobDecoder.LEFT, RobDecoder.LEFT])
	_ok(gyro.mode == RobPiece.SEATED and gyro.host() == spinner, "fall/and turned back in over it")
	await _cmd(rob, [RobDecoder.RIGHT, RobDecoder.RIGHT])
	# As it was played at the holder, a stop out either way: round to slot 5's gyro,
	# down to stop 3 (14 mm over its grip) and close: nothing taken, and the gyro is
	# NOT knocked out of its cup; on down (to stop 5, 14 mm under) the hands stop on
	# its disc, and closed there they take it.
	var other := holder.occupant("GyroSeat5Anchor") as RobGyro
	await _cmd(rob, [RobDecoder.RIGHT, RobDecoder.RIGHT])
	await _cmd(rob, [RobDecoder.DOWN2, RobDecoder.DOWN1, RobDecoder.CLOSE])
	_ok(other != null and rob.held_piece() == null and other.mode == RobPiece.SEATED and other.host() == holder,
		"fall/closed a stop over a gyro in the holder, the claws take nothing and do not knock it out of its cup",
		"%s, lift %d" % [RobPiece.MODE_NAMES[other.mode] if other else "no gyro", rob.drive.lift_index])
	await _cmd(rob, [RobDecoder.OPEN])
	_ok(other.mode == RobPiece.SEATED, "fall/nor as they open again")
	await _cmd(rob, [RobDecoder.DOWN2])
	_ok(rob.drive.lift_index == 5 and absf(rob.hold_xform().origin.y - (other.global_position.y + RobGyro.CLAW_FLOOR)) < 0.0008,
		"fall/sent on down to the bottom stop, the hands stop on its disc", "%.1f mm over its point" % ((rob.hold_xform().origin.y - other.global_position.y) * 1000.0))
	await _cmd(rob, [RobDecoder.CLOSE])
	_ok(rob.held_piece() == other, "fall/and closed there they take it (it could not be picked up again)")
	await _cmd(rob, [RobDecoder.UP2])
	_ok(rob.held_piece() == other and other.global_position.y > holder.anchor_global("GyroSeat5Anchor").y + 0.01, "fall/and lift it out of the cup")
	await _cmd(rob, [RobDecoder.DOWN2, RobDecoder.OPEN])
	_ok(other.mode == RobPiece.SEATED and other.host() == holder, "fall/set back down, it is in its cup again")
	await _cmd(rob, [RobDecoder.UP2, RobDecoder.UP2])
	Engine.time_scale = 1.0
	# By a hand: let go upright 10 cm over the cup (further than a hand's reach to a seat).
	gyro.picked_up.emit(gyro)
	gyro.rpm = 0.0
	gyro.global_transform = Transform3D(Basis.IDENTITY, cup + Vector3(0.004, 0.10, 0.0))
	gyro.freeze = false
	gyro.linear_velocity = Vector3.ZERO
	gyro.settle()
	_eq(gyro.mode, RobPiece.FREE, "fall/let go by a hand 10 cm over the cup, it is loose")
	await _wait(60)
	_ok(gyro.mode == RobPiece.SEATED and gyro.host() == spinner, "fall/and falls into it", RobPiece.MODE_NAMES[gyro.mode])
	# Knocked off, or taken off from its menu, it is not caught again.
	gyro.knock(Vector3(0.15, 0.0, 0.0))
	await _wait(40)
	_eq(gyro.mode, RobPiece.FREE, "fall/knocked off the spinner, it is not caught by the cup it left")
	gyro.global_transform = Transform3D(Basis.IDENTITY, cup)
	gyro.seat_on(spinner, "GyroSeatAnchor")
	await _wait(2)
	gyro.take_off()
	await _wait(40)
	_eq(gyro.mode, RobPiece.FREE, "fall/taken off from its menu, it stays off")
	# The spindle is solid: a ray down over the cup's rim stops at its top, not the box's.
	var top := spinner.anchor_global("SpinPivot").y + RobPrim.aabb_of(spinner.rows(), "Top").end.y
	gyro.global_position = Vector3(2, 0.5, 2)
	gyro.freeze = true
	await _wait(2)
	var q := PhysicsRayQueryParameters3D.create(cup + Vector3(0.008, 0.1, 0), cup + Vector3(0.008, -0.1, 0), 1 << 2)
	var hit: Dictionary = spinner.get_world_3d().direct_space_state.intersect_ray(q)
	_ok(not hit.is_empty() and hit["collider"] == spinner and absf((hit["position"] as Vector3).y - top) < 0.001,
		"fall/the spinner's spindle is solid up to its cup", "hit at %s, top %.4f" % [hit.get("position", "nothing"), top])
	# A spinning gyro let go in the air is not stood there (on whatever is under it).
	gyro.freeze = false
	gyro.rpm = RobGyro.MAX_RPM
	gyro.global_transform = Transform3D(Basis.IDENTITY, Vector3(1.0, 0.12, 1.0))
	gyro.linear_velocity = Vector3.ZERO
	gyro.angular_velocity = Vector3.ZERO
	await _wait(2)
	_ok(not gyro.is_standing(), "fall/a spinning gyro let go 12 cm over the table falls, not stood where it is")
	for i in 90:
		await get_tree().physics_frame
		gyro.rpm = RobGyro.MAX_RPM
	_ok(gyro.is_standing() and gyro.global_position.y < 0.01, "fall/and stands on its point once it is down",
		"standing %s at %.1f mm" % [gyro.is_standing(), gyro.global_position.y * 1000.0])


# ── loose/ ─────────────────────────────────────────────────────────────────────

## What is let go of is really loose: a pad the tray gives up falls, a gyro the hands
## can no longer hold drops, a keyed piece set loose from its menu comes out clear of
## the robot; and the hands stop on what is under them.
func _group_loose() -> void:
	_floor()
	var rob := _robot()
	await _wait(2)
	var gyro_set := RobSets.spawn("rob_gyro_set", self, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.3)))
	var tray: RobGyroTray = null
	var spinner: RobGyroSpinner = null
	var holder: RobGyroHolder = null
	for p: RobPiece in gyro_set:
		_spawned.append(p)
		if p is RobGyroTray: tray = p
		if p is RobGyroSpinner: spinner = p
		if p is RobGyroHolder: holder = p
	await _wait(4)
	# The pad the tray lets go of (its menu's None) is loose again, not frozen in the rail.
	var pad := _add(NES_PAD_SCENE.instantiate() as Node3D, Vector3(0.5, 0.3, 0.5)) as AnimatedController
	await _wait(4)
	tray.stand_pad(pad)
	await _wait(4)
	_ok(tray.standing_pad() == pad and pad.freeze, "loose/the pad stands frozen in the tray")
	var row := -1
	var rows: Array = tray.options_choices()
	for i in rows.size():
		if rows[i]["caption"] == "Controller":
			row = i
	tray.options_choose(row, 0)
	await _wait(3)
	_ok(tray.standing_pad() == null and not pad.freeze, "loose/let go from the tray's menu, the pad is loose again (it hung frozen in the rail)",
		"standing %s, frozen %s" % [tray.standing_pad() != null, pad.freeze])
	pad.freeze = true
	tray.stand_pad(pad)
	await _wait(3)
	# And when the tray itself goes.
	var gone := RobSets.make("rob_gyro_tray", {}) as RobGyroTray
	_add(gone, Vector3(1.0, 0.2, 1.0))
	gone.freeze = true
	var pad2 := _add(NES_PAD_SCENE.instantiate() as Node3D, Vector3(1.0, 0.4, 1.0)) as AnimatedController
	await _wait(4)
	gone.stand_pad(pad2)
	await _wait(3)
	gone.queue_free()
	await _wait(4)
	_ok(not pad2.freeze, "loose/the tray deleted from under it, its pad falls (it hung in the air)")
	# A keyed piece set loose from its menu comes out clear of the robot, and neither is thrown.
	rob.freeze = false
	await _wait(20)
	var rob_at := rob.global_position
	spinner.options_choose(0, 0)
	var fastest := 0.0
	for i in 90:
		await get_tree().physics_frame
		fastest = maxf(fastest, maxf(spinner.linear_velocity.length(), rob.linear_velocity.length()))
	_ok(spinner.mode == RobPiece.FREE and fastest < 1.5 and rob.global_position.distance_to(rob_at) < 0.01,
		"loose/the spinner set loose from its menu comes out without a shove (it was freed inside the robot's base)",
		"fastest %.2f m/s, the robot moved %.1f mm" % [fastest, rob.global_position.distance_to(rob_at) * 1000.0])
	rob.freeze = true
	rob.global_transform = Transform3D.IDENTITY
	await _wait(2)
	spinner.key_into(rob, 1)
	await _wait(2)
	# A hand attachment pulled off while the hands hold a gyro: the gyro drops.
	spinner.switch_slider().set_value(0.0)
	Engine.time_scale = 6.0
	rob.switch_slider().set_value(1.0)
	await _wait(4)
	await _cmd(rob, [])
	await _cmd(rob, [RobDecoder.RIGHT, RobDecoder.DOWN2, RobDecoder.DOWN2, RobDecoder.CLOSE])
	await _cmd(rob, [RobDecoder.UP2])
	var gyro := rob.held_piece() as RobGyro
	_ok(gyro != null, "loose/the robot holds a gyro")
	var hand := rob.hand_on("l")
	hand._on_picked_up(hand)
	await _wait(30)
	_ok(gyro != null and rob.held_piece() == null and gyro.mode != RobPiece.HELD,
		"loose/a hand attachment pulled off, the gyro the hands held drops (it stayed between bare hands)",
		RobPiece.MODE_NAMES[gyro.mode] if gyro else "no gyro")
	hand.attach_to(rob)
	await _wait(2)
	# The hands stop on an empty spinner's cup (they went down through its tower).
	await _cmd(rob, [RobDecoder.OPEN, RobDecoder.UP2, RobDecoder.LEFT, RobDecoder.LEFT, RobDecoder.LEFT])
	await _cmd(rob, [RobDecoder.DOWN2, RobDecoder.DOWN2, RobDecoder.DOWN1])
	var cup := spinner.anchor_global("GyroSeatAnchor")
	var under := rob.hold_xform().origin.y - 0.0098
	_ok(rob.drive.turn_index == 4 and rob.drive.lift_index == 5 and under > cup.y + 0.004,
		"loose/sent to the bottom over the empty spinner, the hands stop on its cup", "their underside %.1f mm from the cup's floor" % ((under - cup.y) * 1000.0))
	# The stop is kept through a save: loaded, the hands are where they stood, not in the cup.
	var rec := rob.save_fields()
	var stood := rob.hold_xform().origin.y
	_ok(rec.has("lift_at"), "loose/a robot stopped short of its stop saves where it stands")
	rob.restore_fields(rec)
	await _wait(90)
	_ok(absf(rob.hold_xform().origin.y - stood) < 0.0005, "loose/saved and loaded there, the hands stand where they stopped",
		"%.1f mm lower" % ((stood - rob.hold_xform().origin.y) * 1000.0))
	# Carrying a gyro down onto one already in a cup: its point stops on the other's
	# top (the two passed through each other). At the holder, where a carried gyro
	# clears a parked one at the top stop.
	var other := holder.occupant("GyroSeat5Anchor") as RobGyro
	await _cmd(rob, [RobDecoder.UP2, RobDecoder.UP2, RobDecoder.UP1])
	gyro.freeze = true
	gyro.global_transform = Transform3D(Basis.IDENTITY, spinner.anchor_global("GyroSeatAnchor"))
	gyro.seat_on(spinner, "GyroSeatAnchor")
	await _cmd(rob, [RobDecoder.DOWN1, RobDecoder.CLOSE])
	_ok(rob.held_piece() == gyro, "loose/the robot takes a gyro off the spinner")
	await _cmd(rob, [RobDecoder.UP1])
	await _cmd(rob, [RobDecoder.RIGHT, RobDecoder.RIGHT, RobDecoder.RIGHT, RobDecoder.RIGHT])
	_ok(other != null and other.mode == RobPiece.SEATED and rob.held_piece() == gyro, "loose/and carries it over the gyro parked in the holder")
	await _cmd(rob, [RobDecoder.DOWN2, RobDecoder.DOWN2])
	_ok(rob.held_piece() == gyro and other.mode == RobPiece.SEATED and gyro.global_position.y > other.global_position.y + RobGyro.TOP - 0.001,
		"loose/sent down onto it, the held gyro's point stops on the parked one's top",
		"%.1f mm over the other's point, the other %s" % [(gyro.global_position.y - other.global_position.y) * 1000.0, RobPiece.MODE_NAMES[other.mode]])
	Engine.time_scale = 1.0
	# Saved switched OFF, the robot seeks home when it is next switched on: only a
	# robot that comes back ON skips the trip.
	rob.switch_slider().set_value(0.0)
	await _wait(4)
	rob.restore_fields({"turn": 0, "lift": 3, "arms_open": true, "led": false})
	await _wait(200)
	Engine.time_scale = 8.0
	rob.switch_slider().set_value(1.0)
	await _wait(4)
	await _cmd(rob, [])
	Engine.time_scale = 1.0
	_ok(rob.drive.turn_index == RobDrive.CENTER and rob.drive.lift_index == 0,
		"loose/loaded switched off and switched on later, it seeks home as at any power-on", "turn %d lift %d" % [rob.drive.turn_index, rob.drive.lift_index])


# ── stack/ ─────────────────────────────────────────────────────────────────────

## Stack-Up's opening: the five blocks stacked on tray 3, red on top (its manual).
## The robot takes the top block off the stack at lift stop 1 and sets it on tray 4
## at stop 5; then the next one (white, now on top) at stop 2, onto the red one.
func _group_stack() -> void:
	var rob := _robot()
	await _wait(2)
	# Home before stacking. The reset turn passes through the top of a
	# five-block stack, as covered by knock/ at the highest lift stop.
	Engine.time_scale = 6.0
	rob.switch_slider().set_value(1.0)
	await _wait(4)
	await _cmd(rob, [])
	var set_pieces := RobSets.spawn("rob_block_set", self, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.3)))
	var trays := {}
	for p: RobPiece in set_pieces:
		_spawned.append(p)
		if p is RobBlockTray:
			trays[(p as RobBlockTray).tray_slot] = p
	await _wait(4)
	# Walk the stack up from tray 3.
	var colors: Array[int] = []
	var at: RobPiece = (trays[3] as RobPiece).occupant("BlockSeatAnchor")
	while at != null and colors.size() < 6:
		colors.append((at as RobBlock).block_color)
		at = at.occupant("StackAnchor")
	_eq(colors, [4, 3, 2, 1, 0] as Array[int], "stack/the five blocks stand on tray 3: green, yellow, blue, white, red on top")
	for n in range(1, 6):
		if n != 3:
			_ok((trays[n] as RobPiece).occupant("BlockSeatAnchor") == null, "stack/tray %d is empty" % n)
	_eq(rob.hand_kind(), "block", "stack/the block hands are on")
	await _cmd(rob, [RobDecoder.DOWN1, RobDecoder.CLOSE])
	var red := rob.held_piece() as RobBlock
	if red != null:
		var offset := red.global_position - (trays[3] as RobPiece).anchor_global("BlockSeatAnchor")
		_ok(Vector2(offset.x, offset.z).length() < 0.0001, "stack/red stays over its seat on pickup")
	var gap := rob.hand_on("l").claw_global().distance_to(rob.hand_on("r").claw_global())
	_ok(gap < 0.0001, "stack/the two pads touch opposite sides of red without crossing", "axis error %.3f mm" % (gap * 1000))
	await _cmd(rob, [RobDecoder.CLOSE])
	_ok(rob.held_piece() == red and absf(rob.drive.arm_deg - 11.142) < 0.01, "stack/repeated CLOSE keeps the block-width stop")
	_ok(red != null and red.block_color == 0, "stack/closing at lift 1 over tray 3 takes the red block off the top",
		"held %s" % (rob.held_piece().name if rob.held_piece() else "nothing"))
	await _cmd(rob, [RobDecoder.UP1, RobDecoder.RIGHT, RobDecoder.DOWN1, RobDecoder.DOWN1, RobDecoder.DOWN1, RobDecoder.DOWN1,
		RobDecoder.DOWN1, RobDecoder.OPEN])
	_ok(red != null and red.mode == RobPiece.SEATED and red.host() == trays[4], "stack/set down at slot 4, lift 5, it stands on tray 4",
		"%s on %s" % [RobPiece.MODE_NAMES[red.mode] if red else "-", red.host().name if red and red.host() else "-"])
	# Up clear of the stack, over it, down onto white: turned in at white's height,
	# the hand would sweep it off (knock/).
	await _cmd(rob, [RobDecoder.UP2, RobDecoder.UP2, RobDecoder.UP1, RobDecoder.LEFT, RobDecoder.DOWN1, RobDecoder.DOWN1,
		RobDecoder.CLOSE])
	var white := rob.held_piece() as RobBlock
	_ok(white != null and white.block_color == 1, "stack/back at tray 3, lift 2, the white block comes off the top")
	# Lifted off blue's cone first, then over to tray 4 and down onto red.
	await _cmd(rob, [RobDecoder.UP1, RobDecoder.RIGHT, RobDecoder.DOWN1, RobDecoder.DOWN1, RobDecoder.DOWN1, RobDecoder.OPEN])
	_ok(white != null and white.mode == RobPiece.SEATED and white.host() == red, "stack/set down over tray 4 at lift 4, it stands on the red one")
	var knocked := 0
	for p: RobPiece in set_pieces:
		if p is RobBlock and p.mode == RobPiece.FREE:
			knocked += 1
	_eq(knocked, 0, "stack/lifting before turning, nothing was knocked over")
	await _cmd(rob, [RobDecoder.UP2, RobDecoder.UP2, RobDecoder.CLOSE])
	_ok(rob.held_piece() == null and is_equal_approx(rob.drive.arm_deg, 2.5), "stack/empty hands still close pad to pad")
	Engine.time_scale = 1.0


# ── knock/ top/ ────────────────────────────────────────────────────────────────

func _floor() -> void:
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3, 0.1, 3)
	col.shape = box
	floor_body.add_child(col)
	add_child(floor_body)
	floor_body.position = Vector3(0, -0.05, 0)
	_spawned.append(floor_body)


## Sweep in from each side at every stop. From the table, the lower edge
## of the hand starts at 118.65 mm and drops 14 mm per stop. The stack's
## five rims are at 125.2, 109.8, 94.4, 79.0 and 63.6 mm (red to green).
func _group_knock() -> void:
	for direction: int in [RobDecoder.LEFT, RobDecoder.RIGHT]:
		for lift in RobDrive.LIFT_STOPS:
			await _turn_into_stack(direction, lift)
			await _clear()


func _turn_into_stack(direction: int, lift: int) -> void:
	_floor()
	var rob := _robot()
	await _wait(2)
	var pieces := RobSets.spawn("rob_block_set", self, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.3)))
	var by_color := {}
	for p: RobPiece in pieces:
		_spawned.append(p)
		if p is RobBlock:
			by_color[(p as RobBlock).block_color] = p
	await _wait(4)
	var lowest := by_color[mini(lift, 4)] as RobPiece
	var seated_at := lowest.global_position
	var start := 1 if direction == RobDecoder.LEFT else 3
	rob.restore_fields({"turn": start, "lift": lift, "arms_open": true, "led": false})
	rob.switch_slider().set_value(1.0)
	await _wait(4)
	# A loose block can land back on the tray. Measure its excursion
	# throughout the turn rather than where it happens to settle.
	var excursion := 0.0
	rob.drive.command(direction)
	for tick in 180:
		await get_tree().physics_frame
		excursion = maxf(excursion, lowest.global_position.distance_to(seated_at))
		if tick >= 12 and rob.drive.is_idle():
			break
	await _wait(12)
	var states := []
	var expected := []
	for c in 5:
		states.append(RobPiece.MODE_NAMES[(by_color[c] as RobPiece).mode])
		expected.append("free" if c <= lift else "seated")
	var label := "knock/%s lift %d" % [RobDecoder.command_name(direction), lift]
	_eq(states, expected, label + " sweeps only the rims reached by the hand")
	_ok(not lowest.freeze and excursion > 0.01,
		label + " dislodges the lowest contacted block", "travel %.2f mm" % (excursion * 1000.0))


## A gyro let go on the table: spinning, it stands on its point, precessing; slow, it
## falls over.
func _group_top() -> void:
	_floor()
	var gyro := RobSets.make("rob_gyro", {}) as RobGyro
	_add(gyro, Vector3(0.5, 0.002, 0.5))
	await _wait(3)
	gyro.rpm = RobGyro.MAX_RPM
	gyro.freeze = false
	gyro.angular_velocity = Vector3(0.6, 0, 0.2)
	var tilt := 0.0
	for i in 120:
		await get_tree().physics_frame
		gyro.rpm = RobGyro.MAX_RPM
		if i > 30:
			tilt = maxf(tilt, rad_to_deg(gyro.global_basis.y.angle_to(Vector3.UP)))
	_ok(tilt < 20.0 and tilt > 0.3, "top/spinning, it stands on its point, wobbling a little", "%.1f degrees at most" % tilt)
	_ok(gyro.global_position.y < 0.01, "top/on the table")
	gyro.rpm = RobGyro.STAND_RPM - 50.0
	for i in 150:
		await get_tree().physics_frame
	# A low wide disc over a short point falls onto its rim and point, about 11
	# degrees over (Jolt lets the point sit a little into the table: less here).
	var lean := rad_to_deg(gyro.global_basis.y.angle_to(Vector3.UP))
	_ok(not gyro.is_standing() and not gyro.freeze and lean > 3.0, "top/too slow to stand, it falls over onto its rim",
		"%.1f degrees, standing %s" % [lean, gyro.is_standing()])
	# From 550 rpm: on its rim it has rubbed to a stop in those 2.5 s (standing, run
	# down at RUN_DOWN, it would still turn for 25 s).
	_ok(gyro.rpm == 0.0, "top/on its rim, it rubs to a stop quickly", "%.0f rpm left" % gyro.rpm)
	# Parked spinning in a holder's rubber cup it is braked: still within two seconds
	# from full speed, where in a hand (or on the stopped spinner) it has barely slowed.
	var holder := RobSets.make("rob_gyro_holder", {}) as RobGyroHolder
	_add(holder, Vector3(1.5, 0.0, 1.5))
	holder.freeze = true
	var spinner := RobSets.make("rob_gyro_spinner", {}) as RobGyroSpinner
	_add(spinner, Vector3(2.0, 0.0, 1.5))
	spinner.freeze = true
	var other := RobSets.make("rob_gyro", {}) as RobGyro
	_add(other)
	await _wait(3)
	gyro.rpm = RobGyro.MAX_RPM
	other.rpm = RobGyro.MAX_RPM
	gyro.seat_on(holder, "GyroSeat4Anchor")
	other.seat_on(spinner, "GyroSeatAnchor")
	var hz := Engine.physics_ticks_per_second
	await _wait(hz / 2)
	_ok(gyro.rpm < RobGyro.MAX_RPM * 0.8 and gyro.rpm > 0.0, "top/parked spinning in the holder's cup, it is slowing fast", "%.0f rpm after half a second" % gyro.rpm)
	await _wait(hz * 3 / 2)
	_ok(gyro.rpm == 0.0, "top/and is still within two seconds", "%.0f rpm left" % gyro.rpm)
	_ok(other.rpm > RobGyro.MAX_RPM * 0.95, "top/while one on the stopped spinner has barely slowed", "%.0f rpm" % other.rpm)


# ── bay/ cord/ ─────────────────────────────────────────────────────────────────

## Four AA on the model's seats under R.O.B.'s base, one D in the spinner; each
## supply dead with its bay empty (power simulation on) and live once filled.
func _group_bay() -> void:
	AppPrefs.power_simulation = true
	var rob := _robot()
	var spinner := _add(RobSets.make("rob_gyro_spinner", {}), Vector3(0.5, 0, 0)) as RobGyroSpinner
	spinner.freeze = true
	await _wait(4)
	var seats: Array = CellSlots.of(rob).seats() if CellSlots.of(rob) != null else []
	seats.sort()
	_eq(seats, ["BatteryAA1", "BatteryAA2", "BatteryAA3", "BatteryAA4"], "bay/R.O.B. has four AA seats, the model's")
	var far := 0.0
	for n in range(1, 5):
		var zone := CellSlots.of(rob).slot("BatteryAA%d" % n)
		far = maxf(far, zone.global_position.distance_to(rob.rig("BatteryAA%d" % n).global_position))
	_ok(far < 0.001, "bay/each seat where the model has it (two rows of two)", "%.2f mm" % (far * 1000.0))
	_ok(CoverSlots.of(rob) != null and CoverSlots.of(rob).slot("nes_rob_battery_cover") != null, "bay/under a cover")
	_ok(not bool(rob.power_input().own_supply()["supplied"]), "bay/with no cells in, its supply is dead")
	var spin_seats: Array = CellSlots.of(spinner).seats() if CellSlots.of(spinner) != null else []
	_eq(spin_seats, ["BatteryD1"], "bay/the spinner has one D seat, the model's")
	_ok(not bool(spinner.power_input().own_supply()["supplied"]), "bay/empty, its supply is dead")
	# (A room with no wall outlet powers everything anyway, MainsPower.room_has_mains,
	# so it is the bay's own supply that is asked, as super_scope_tests does.)
	spinner.switch_slider().set_value(1.0)
	BatteryBay.fill(rob)
	BatteryBay.fill(spinner)
	for i in 20:
		await get_tree().process_frame
	_ok(bool(rob.power_input().own_supply()["supplied"]), "bay/four AA in, R.O.B. has power")
	_ok(bool(spinner.power_input().own_supply()["supplied"]) and spinner.is_spinning(), "bay/a D cell in, the spinner has power and spins")
	for n: Node in get_tree().get_nodes_in_group("spawned"):
		if n is Node3D and not _spawned.has(n) and n.get_parent() == self:
			_spawned.append(n)
	AppPrefs.power_simulation = false


## The coiled cord between the shoulder block's boot and the base's grommet: it
## starts and ends at the model's two cord ends and stretches as the body rises.
func _group_cord() -> void:
	var rob := _robot()
	await _wait(2)
	var cord := rob.get_node_or_null("CoilCord") as MeshInstance3D
	_ok(cord != null and cord.mesh != null and cord.mesh.get_surface_count() == 1, "cord/a coiled cord is drawn")
	if cord == null or cord.mesh.get_surface_count() == 0:
		return
	var verts: PackedVector3Array = cord.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var ends := rob.cord_ends()
	var gap := NesRob.CORD_COIL_R + NesRob.CORD_WIRE_R + 0.0005
	_ok(verts[0].distance_to(ends[0]) < gap and verts[verts.size() - 1].distance_to(ends[2]) < gap,
		"cord/from the body's boot to the base's grommet")
	var low := INF
	for v in verts:
		low = minf(low, v.y)
	_ok(low > 0.0, "cord/it stays above the table")
	rob.drive.set_pose(2, 5, true, false)
	rob._apply_pose()
	var verts2: PackedVector3Array = cord.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	_ok(verts2[0].distance_to(rob.cord_ends()[0]) < gap, "cord/the body lowered, its end follows the boot")
	_ok(verts2[0].y < verts[0].y - 0.06, "cord/70 mm lower")
	rob.drive.set_pose(0, 0, true, false)
	rob._apply_pose()
	var verts3: PackedVector3Array = cord.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	_ok(verts3[0].distance_to(rob.cord_ends()[0]) < gap and verts3[0].x > 0.03, "cord/the body turned to slot 5 (-124.7), its back and the cord swing round to +X")


# ── hand/ key/ ─────────────────────────────────────────────────────────────────

func _group_hand() -> void:
	var rob := _robot()
	await _wait(2)
	var hand := RobSets.make("rob_hand", {"kind": "block", "side": "r"}) as RobHandAttachment
	_add(hand, rob.grip_anchor("r").global_position + Vector3(0.01, 0.01, 0.0))
	await _wait(2)
	hand.settle()
	await _wait(2)
	_ok(hand.mode == RobPiece.ON_HAND and rob.hand_on("r") == hand, "hand/a block hand let go at the right hand slips on")
	_ok(is_equal_approx(rob.arm_stop_deg(), 2.5), "hand/and the arms now stop at 2.5 degrees")
	_ok(hand.global_position.distance_to(rob.grip_anchor("r").global_position) < 0.001, "hand/it sits on the hand's face")
	var left := RobSets.make("rob_hand", {"kind": "gyro", "side": "l"}) as RobHandAttachment
	_add(left, rob.grip_anchor("r").global_position)
	await _wait(2)
	left.settle()
	await _wait(2)
	_ok(left.mode == RobPiece.FREE, "hand/a left hand does not go on the right")
	hand._on_picked_up(hand)
	await _wait(2)
	_ok(rob.hand_on("r") == null, "hand/taken by a hand, it is off")


func _group_key() -> void:
	var rob := _robot()
	await _wait(2)
	var holder := RobSets.make("rob_gyro_holder", {}) as RobPiece
	_add(holder)
	holder.global_transform = rob.slot_anchor(4).global_transform * holder.anchor_local("Slot4Anchor").affine_inverse() \
		* Transform3D(Basis(Vector3.UP, deg_to_rad(10)), Vector3(0.01, 0.01, 0.0))
	await _wait(2)
	holder.settle()
	await _wait(2)
	_eq(holder.mode, RobPiece.KEYED, "key/the holder let go near slots 4 and 5 keys in")
	_ok(holder.anchor_global("Slot5Anchor").distance_to(rob.slot_anchor(5).global_position) < 0.002,
		"key/both its keys are in their slots")
	var tray := RobSets.make("rob_block_tray", {"tray_slot": 5}) as RobPiece
	_add(tray)
	tray.global_transform = rob.slot_anchor(5).global_transform * tray.anchor_local("SlotAnchor").affine_inverse()
	await _wait(2)
	tray.settle()
	await _wait(2)
	_eq(tray.mode, RobPiece.FREE, "key/a block tray for slot 5 does not key in where the holder is")
	# A block tray is one part, alike for every slot: a loose one (the middle slot's
	# arm) let go at slot 2 keys in there and takes slot 2's arm, the block on it
	# riding along; at slot 5, which the holder fills, it does not key in.
	var loose := RobSets.make("rob_block_tray", {}) as RobBlockTray
	_add(loose)
	await _wait(2)
	_eq(loose.tray_slot, RobBlockTray.LOOSE_SHAPE, "key/a loose block tray wears the middle slot's arm")
	var block := RobSets.make("rob_block", {"block_color": 2}) as RobBlock
	_add(block)
	await _wait(2)
	block.seat_on(loose, "BlockSeatAnchor")
	loose.global_transform = rob.slot_anchor(2).global_transform * loose.anchor_local("SlotAnchor").affine_inverse() \
		* Transform3D(Basis(Vector3.UP, deg_to_rad(-8)), Vector3(0.008, 0.01, -0.006))
	await _wait(2)
	loose.settle()
	await _wait(3)
	_ok(loose.mode == RobPiece.KEYED and loose.host() == rob and loose.tray_slot == 2,
		"key/let go at slot 2, it keys in there and wears slot 2's arm", "%s, shape %d" % [RobPiece.MODE_NAMES[loose.mode], loose.tray_slot])
	_ok(loose.anchor_global("SlotAnchor").distance_to(rob.slot_anchor(2).global_position) < 0.001, "key/its key in slot 2's notch")
	var shape2 := RobPrim.rest_xform(RobGeometry.PARTS["blocktray2"], "BlockSeatAnchor")
	var want_dish := (rob.global_transform * RobPrim.rest_xform(RobGeometry.ROB, "Slot2Anchor")
		* RobPrim.rest_xform(RobGeometry.PARTS["blocktray2"], "SlotAnchor").affine_inverse() * shape2).origin
	_ok(loose.anchor_global("BlockSeatAnchor").distance_to(want_dish) < 0.001, "key/its dish where slot 2's tray puts it (under the hands)")
	_ok(loose.rig("BlockTray") != null and loose.rig("BlockTray").get_child_count() > 0, "key/its stand-in built again in the new shape")
	_ok(block.mode == RobPiece.SEATED and block.host() == loose
		and block.global_position.distance_to(loose.anchor_global("BlockSeatAnchor")) < 0.001, "key/the block on it rode along")
	var other := RobSets.make("rob_block_tray", {}) as RobBlockTray
	_add(other)
	await _wait(2)
	other.global_transform = rob.slot_anchor(2).global_transform * other.anchor_local("SlotAnchor").affine_inverse()
	await _wait(2)
	other.settle()
	await _wait(2)
	_ok(other.mode == RobPiece.FREE or other.host_anchor() != "Slot2Anchor", "key/a second tray at slot 2, which the first fills, does not key in there")
	var far := RobSets.make("rob_gyro_spinner", {}) as RobPiece
	_add(far, Vector3(1.0, 0, 1.0))
	await _wait(2)
	far.settle()
	_eq(far.mode, RobPiece.FREE, "key/the spinner let go far away stays loose")


# ── save/ ──────────────────────────────────────────────────────────────────────

func _group_save() -> void:
	var rob := _robot()
	rob.variant = "nes"
	await _wait(2)
	var pad := _add(NES_PAD_SCENE.instantiate() as Node3D, Vector3(0.6, 0.1, 0.4)) as AnimatedController
	pad.freeze = true
	var pieces := RobSets.spawn("rob_gyro_set", self, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.3)))
	var tray: RobGyroTray = null
	for p: RobPiece in pieces:
		_spawned.append(p)
		if p is RobGyroTray: tray = p
	await _wait(4)
	tray.stand_pad(pad)
	rob.drive.set_pose(1, 4, false, true)
	rob._apply_pose()
	await _wait(2)
	var sp := ScenePersistence.new()
	var ids := {rob: 1, pad: 2}
	var next := 3
	for p: RobPiece in pieces:
		ids[p] = next
		next += 1
	var room: Array = [sp.serialize_node(rob, 1, ids), sp.serialize_node(pad, 2, ids)]
	for p: RobPiece in pieces:
		room.append(sp.serialize_node(p, ids[p], ids))
	var rrec: Dictionary = room[0]
	_eq(str(rrec.get("type", "")), "nes_rob", "save/the robot has an entry")
	_eq([int(rrec.get("turn", -1)), int(rrec.get("lift", -1)), bool(rrec.get("arms_open", true)), bool(rrec.get("led", false))],
		[1, 4, false, true], "save/with its motors")
	var types := {}
	for rec: Dictionary in room.slice(2):
		types[str(rec.get("type", ""))] = rec
	for t: String in ["rob_gyro", "rob_gyro_holder", "rob_gyro_tray", "rob_gyro_spinner", "rob_hand"]:
		_ok(types.has(t), "save/a %s entry" % t)
	_ok(types.has("rob_gyro_tray") and (types["rob_gyro_tray"] as Dictionary).get("rob_pad") == 2, "save/the tray names its pad")
	_eq(ScenePersistence._objects_validation_error(room), "", "save/the room's entries validate")
	# Back again: rebuilt, put in the room, their links restored as a load does.
	var back: Dictionary = {}
	for rec: Dictionary in room:
		if int(rec["id"]) == 2:
			back[2] = pad
			continue
		var obj := sp.deserialize_object(rec) as Node3D
		_ok(obj != null, "save/%s is rebuilt" % rec["type"])
		if obj == null:
			return
		obj.set_meta(CoverSlots.RESTORING, true)
		add_child(obj)
		obj.add_to_group("spawned")
		_spawned.append(obj)
		back[int(rec["id"])] = obj
	for n: Node in [rob] + pieces:
		n.queue_free()
	await _wait(3)
	for rec: Dictionary in room:
		var obj: Node = back[int(rec["id"])]
		if obj is NesRob:
			sp._restore_rob(self, int(rec["id"]), obj, back, rec)
		elif obj is RobPiece:
			sp._restore_rob_piece(self, int(rec["id"]), obj, back, rec)
	await _wait(4)
	var rob2 := back[1] as NesRob
	_eq([rob2.drive.turn_index, rob2.drive.lift_index, rob2.drive.arms_open, rob2.drive.led_on], [1, 4, false, true],
		"save/the robot's motors are back")
	var gyros := 0
	var keyed := 0
	var hands := 0
	var tray2: RobGyroTray = null
	for o: Variant in back.values():
		var p := o as RobPiece
		if p == null:
			continue
		if p is RobGyro and p.mode == RobPiece.SEATED and p.host() is RobGyroHolder:
			gyros += 1
		if p.mode == RobPiece.KEYED and p.host() == rob2:
			keyed += 1
		if p is RobHandAttachment and p.mode == RobPiece.ON_HAND:
			hands += 1
		if p is RobGyroTray:
			tray2 = p
	# The arms were set closed over slot 4's cup: the robot took that gyro before the
	# save, and holds it again after.
	_eq(gyros, 1, "save/the other gyro back in its cup")
	_ok(rob2.held_piece() is RobGyro and rob2.held_piece().held_by() == rob2, "save/the gyro the robot held is held again")
	_eq(keyed, 3, "save/the holder, tray and spinner keyed into the restored robot")
	_eq(hands, 2, "save/the gyro hands back on")
	_eq(rob2.hand_kind(), "gyro", "save/and the robot knows")
	_ok(tray2 != null and tray2.standing_pad() == pad, "save/the pad stands in the tray again")


# ── spawn/ ─────────────────────────────────────────────────────────────────────

func _group_spawn() -> void:
	var nes: Array = []
	for item: Dictionary in SpawnCatalog.items_for("nes"):
		nes.append(str(item.get("spawn", "")))
	for token: String in ["nes_rob", "rob_gyro_set", "rob_block_set", "battery_aa", "battery_d"]:
		_ok(nes.has(token), "spawn/the NES card offers %s" % token)
	var fc: Array = []
	for item: Dictionary in SpawnCatalog.items_for("famicom"):
		fc.append(str(item.get("spawn", "")))
	for token: String in ["famicom_robot", "rob_gyro_set_hvc", "rob_block_set_hvc"]:
		_ok(fc.has(token), "spawn/the Famicom card offers %s" % token)
	var classes := {"nes_rob": NesRob, "rob_gyro": RobGyro, "rob_gyro_holder": RobGyroHolder,
		"rob_gyro_tray": RobGyroTray, "rob_gyro_spinner": RobGyroSpinner, "rob_hand": RobHandAttachment,
		"rob_block": RobBlock, "rob_block_tray": RobBlockTray}
	for t: String in classes:
		var obj := ScenePersistence.instantiate(t)
		_ok(is_instance_of(obj, classes[t]), "spawn/%s builds its piece" % t)
		if obj != null:
			obj.free()
	# Held, a set's tile offers the whole set first, then each piece alone.
	for card: String in ["nes", "famicom"]:
		for item: Dictionary in SpawnCatalog.items_for(card):
			var tok := str(item.get("spawn", ""))
			if not RobSets.is_set(tok):
				continue
			var vs: Array = item.get("variants", [])
			var ids: Array = vs.map(func(v: Dictionary) -> String: return str(v.get("id", "")))
			_ok(not ids.is_empty() and ids[0] == "set", "spawn/%s's %s: held, the whole set first" % [card, tok])
			_eq(ids.size(), 7 if tok.begins_with("rob_gyro_set") else 9, "spawn/%s's %s offers every piece (one block tray: the five are alike)" % [card, tok])
			var wrong: Array[String] = []
			for id: String in ids.slice(1):
				var one := RobSets.piece_for(tok, id)
				if one == null or one.variant != ("hvc" if tok.ends_with("_hvc") else "nes"):
					wrong.append(id)
				if one != null:
					one.free()
			_eq(wrong, [] as Array[String], "spawn/%s's %s: each piece builds alone, in its edition" % [card, tok])
	_ok(RobSets.piece_for("rob_gyro_set", "set") == null, "spawn/\"set\" is the whole set, no single piece")
	var checks := {"gyro": [RobGyro, ""], "gyro_hand_r": [RobHandAttachment, "gyro/r"], "block_hand_l": [RobHandAttachment, "block/l"],
		"block_blue": [RobBlock, "2"], "block_tray": [RobBlockTray, "3"], "gyro_tray": [RobGyroTray, ""]}
	for id: String in checks:
		var one := RobSets.piece_for("rob_block_set" if id.begins_with("block") else "rob_gyro_set", id)
		var want: Array = checks[id]
		var detail := ""
		if one is RobHandAttachment:
			detail = "%s/%s" % [(one as RobHandAttachment).kind, (one as RobHandAttachment).side]
		elif one is RobBlock:
			detail = str((one as RobBlock).block_color)
		elif one is RobBlockTray:
			detail = str((one as RobBlockTray).tray_slot)
		_ok(is_instance_of(one, want[0]) and detail == str(want[1]), "spawn/%s builds the right piece (%s)" % [id, detail])
		if one != null:
			one.free()
	var lone := RobSets.spawn("rob_block_set_hvc", self, Transform3D(Basis.IDENTITY, Vector3(3, 0, 3)))
	for p: Node in lone:
		_spawned.append(p)
	await _wait(2)
	var free := 0
	for p: RobPiece in lone:
		if p.mode == RobPiece.FREE and p.variant == "hvc":
			free += 1
	_eq([lone.size(), free], [12, 12], "spawn/with no robot near, the Block Set's 12 pieces lie loose, in the Famicom's colors")


# ── Sound ──────────────────────────────────────────────────────────────────────

## The motors' sounds (RobMotorSounds, RobSpinnerSound, PcmLoopVoice). Phases are
## on physics time and the mixer is a pure render(), so none of it needs an audio
## device; how it SOUNDS is the headset's.
func _group_audio() -> void:
	# The assets: every take imported uncompressed (QOA loads as zero frames,
	# silently) and decoded by the game's own PcmClip.
	var paths := RobMotorSounds.all_paths()
	paths.append_array([RobSpinnerSound.UP, RobSpinnerSound.LOOP, RobSpinnerSound.DOWN])
	_eq(paths.size(), 39, "audio/39 takes named")
	var bad := []
	for path: String in paths:
		var imp := FileAccess.get_file_as_string(path + ".import")
		if not imp.contains("compress/mode=0") or PcmClip.load_frames(path).is_empty():
			bad.append(path.get_file())
	_ok(bad.is_empty(), "audio/every take imports uncompressed and decodes to frames", str(bad))

	# The mixer, on made-up clips: a start hands over to its loop with no jump, the
	# loop wraps, a fade reaches silence, a gain scales.
	var v := PcmLoopVoice.new()
	add_child(v)
	_spawned.append(v)
	var fade := v.fade_frames()
	var start := PackedVector2Array()
	start.resize(1000)
	start.fill(Vector2(0.5, 0.5))
	var loop := PackedVector2Array()
	loop.resize(700)
	loop.fill(Vector2(0.25, 0.25))
	v.play(start, 0, 1.0, false, "start", loop, true, "loop")
	var out := v.render(1000 - fade - 10)
	_eq(v.tag(), "start", "audio/voice: the start plays first")
	out.append_array(v.render(fade + 20))
	_eq(v.tag(), "loop", "audio/voice: and hands over to its loop by itself")
	out.append_array(v.render(3000))
	var jump := 0.0
	var quiet := 0
	for i in range(fade, out.size()):
		jump = maxf(jump, absf(out[i].x - out[i - 1].x))
		if out[i].x <= 0.0:
			quiet += 1
	_ok(jump < 0.01, "audio/voice: no step at the handover or the wrap (0.5 -> 0.25 crossfaded)", "largest step %.4f" % jump)
	_eq(quiet, 0, "audio/voice: the loop never runs dry")
	v.fade_out()
	v.render(fade)
	var after := v.render(200)
	_ok(not v.is_playing() and after[199] == Vector2.ZERO, "audio/voice: a fade-out ends in silence")
	v.play(loop, 0, 0.5, true, "loop")
	v.render(fade)
	_ok(is_equal_approx(v.render(4)[0].x, 0.125), "audio/voice: a clip plays at its gain")

	# The level curves the coast-down and a restart lean on.
	_ok(is_equal_approx(RobMotorSounds.level_at(RobMotorSounds.STOP_DB, 0.125), -2.5), "audio/the coast-down's level between two points")
	_ok(absf(RobMotorSounds.time_at_level(RobMotorSounds.START_DB, -7.0) - 0.10) < 0.001, "audio/the spin-up reaches -7 dB at 100 ms")

	# A robot driven by commands.
	var rob := _robot()
	await _wait(4)
	var ms := rob.motor_sounds()
	_ok(ms != null, "audio/the robot has its motor sounds")
	for i in 600:
		if RobMotorSounds.banks_ready():
			break
		await get_tree().physics_frame
	_ok(RobMotorSounds.banks_ready(), "audio/every motor take decoded")
	Engine.time_scale = 6.0
	rob.switch_slider().set_value(1.0)
	await _wait(4)
	await _cmd(rob, [])
	await _settle_motors(ms)
	_ok(ms.engagements.any(func(e: Dictionary) -> bool: return e["motor"] == "turn"), "audio/the trip home at power-on is heard")
	ms.engagements.clear()
	# Two turns queued back to back: one engagement, one take.
	await _cmd(rob, [RobDecoder.RIGHT, RobDecoder.RIGHT])
	_eq(_motors(ms), ["turn"], "audio/two queued turns are ONE turn engagement")
	await _settle_motors(ms)
	_eq(ms.phase("turn"), RobMotorSounds.IDLE, "audio/and the turn motor coasts down to idle")
	# Nothing moves, nothing heard: UP at the top stop (clamped), the LED.
	ms.engagements.clear()
	await _cmd(rob, [RobDecoder.UP1, RobDecoder.LED_ON])
	_eq(_motors(ms), [], "audio/UP at the top and the LED make no sound")
	await _cmd(rob, [RobDecoder.DOWN1])
	await _cmd(rob, [RobDecoder.CLOSE])
	_eq(_motors(ms), ["lift", "arm"], "audio/DOWN is the lift, CLOSE the arms")
	_eq(ms.bank("lift"), "lift", "audio/empty hands: the unloaded lift")
	# A load puts the motors where they were, with no travel: silent.
	await _settle_motors(ms)
	ms.engagements.clear()
	rob.drive.set_pose(4, 3, true, false)
	rob.call("_apply_pose")
	await _wait(10)
	_eq(_motors(ms), [], "audio/a restored pose makes no sound")
	# Switched off mid-turn: the turn motor coasts down, nothing is left running.
	await _cmd(rob, [RobDecoder.RIGHT])
	rob.drive.command(RobDecoder.LEFT)
	for i in 30:
		await get_tree().physics_frame
		if ms.phase("turn") == RobMotorSounds.RUNNING:
			break
	_eq(ms.phase("turn"), RobMotorSounds.RUNNING, "audio/a turn is running")
	rob.switch_slider().set_value(0.0)
	await _wait(3)
	_eq(ms.phase("turn"), RobMotorSounds.STOPPING, "audio/switched off mid-turn, it coasts down")
	await _settle_motors(ms)
	_eq([ms.phase("turn"), ms.phase("lift"), ms.phase("arm")], [0, 0, 0], "audio/and every motor is idle after")
	# Freed while a motor runs: no error, no voice left behind.
	rob.switch_slider().set_value(1.0)
	await _wait(4)
	await _cmd(rob, [])
	rob.drive.command(RobDecoder.LEFT)
	await _wait(6)
	var voice := ms.voice("turn")
	rob.queue_free()
	await _wait(3)
	_ok(not is_instance_valid(voice), "audio/a freed robot takes its voices with it")
	Engine.time_scale = 1.0
	await _clear()

	# The lift carrying a gyro is the loaded bank.
	rob = _robot()
	await _wait(2)
	var gyro_set := RobSets.spawn("rob_gyro_set", self, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.3)))
	var spinner: RobGyroSpinner = null
	var holder: RobGyroHolder = null
	for p: RobPiece in gyro_set:
		_spawned.append(p)
		if p is RobGyroSpinner: spinner = p
		if p is RobGyroHolder: holder = p
	await _wait(4)
	ms = rob.motor_sounds()
	Engine.time_scale = 6.0
	rob.switch_slider().set_value(1.0)
	await _wait(4)
	await _cmd(rob, [])
	await _cmd(rob, [RobDecoder.RIGHT, RobDecoder.DOWN2, RobDecoder.DOWN2, RobDecoder.CLOSE])
	_ok(rob.held_piece() is RobGyro, "audio/the hands took a gyro")
	ms.engagements.clear()
	await _cmd(rob, [RobDecoder.UP2])
	_eq(_motors(ms), ["lift"], "audio/UP with a gyro is one lift engagement")
	_ok(not ms.engagements.is_empty() and ms.engagements[-1]["bank"] == "lift_loaded", "audio/on the LOADED bank",
		str(ms.engagements))

	# The spinner: up, at speed, down; on and off part way keep its speed.
	var ss: RobSpinnerSound = spinner.spinner_sound()
	_ok(ss != null and ss.phase() == RobSpinnerSound.OFF, "audio/the spinner is silent switched off")
	spinner.switch_slider().set_value(1.0)
	await _wait(3)
	_eq(ss.phase(), RobSpinnerSound.SPINNING_UP, "audio/switched on, the spinner spins up")
	await _until(func() -> bool: return ss.phase() == RobSpinnerSound.RUNNING, 1200)
	_eq(ss.phase(), RobSpinnerSound.RUNNING, "audio/after its spin-up it runs at speed")
	spinner.switch_slider().set_value(0.0)
	await _wait(3)
	_eq(ss.phase(), RobSpinnerSound.RUNNING_DOWN, "audio/switched off, it runs down")
	await _until(func() -> bool: return ss.hz() < 70.0, 600)
	var hz := ss.hz()
	spinner.switch_slider().set_value(1.0)
	await _wait(1)
	_eq(ss.phase(), RobSpinnerSound.SPINNING_UP, "audio/on again part way down, it spins up again")
	_ok(absf(ss.hz() - hz) < 1.5 and ss.hz() > RobSpinnerSound.UP_FROM_HZ + 2.0, "audio/from the speed it had fallen to, not from rest",
		"%.1f Hz down, %.1f Hz up" % [hz, ss.hz()])
	await _wait(10)
	_eq(ss.phase(), RobSpinnerSound.SPINNING_UP, "audio/still on its way up")
	hz = ss.hz()
	spinner.switch_slider().set_value(0.0)
	await _wait(1)
	_ok(absf(ss.hz() - hz) < 1.5, "audio/off part way up, it runs down from the speed it had", "%.1f Hz up, %.1f Hz down" % [hz, ss.hz()])
	await _until(func() -> bool: return ss.phase() == RobSpinnerSound.OFF, 1500)
	_eq(ss.phase(), RobSpinnerSound.OFF, "audio/and stops when it has run down")
	Engine.time_scale = 1.0


## Up to `frames` physics frames, until `cond` holds.
func _until(cond: Callable, frames: int) -> void:
	for i in frames:
		if cond.call():
			return
		await get_tree().physics_frame


## The motors engaged since the log was cleared, in order.
func _motors(ms: RobMotorSounds) -> Array:
	return ms.engagements.map(func(e: Dictionary) -> String: return e["motor"])


## Every motor coasted down.
func _settle_motors(ms: RobMotorSounds) -> void:
	for i in 300:
		await get_tree().physics_frame
		if ms.phase("turn") == RobMotorSounds.IDLE and ms.phase("lift") == RobMotorSounds.IDLE and ms.phase("arm") == RobMotorSounds.IDLE:
			return


func _group_trash() -> void:
	_floor()
	var rob := _robot()
	await _wait(2)
	var tray: RobGyroTray = null
	for p: RobPiece in RobSets.spawn("rob_gyro_set", self, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.3))):
		_spawned.append(p)
		if p is RobGyroTray: tray = p
	await _wait(4)
	var pad := _add(NES_PAD_SCENE.instantiate() as Node3D, Vector3(0.5, 0.3, 0.5)) as AnimatedController
	await _wait(4)
	tray.stand_pad(pad)
	await _wait(4)
	_ok(tray.mode == RobPiece.KEYED and tray.standing_pad() == pad, "trash/the tray is keyed on the robot, the pad standing in it")
	var pad_y := pad.global_position.y
	var tray_y := tray.global_position.y
	# The can's own path: Trash.delete_with_dependents ends in Vanish.free_node.
	Trash.delete_with_dependents(rob)
	await _wait(15)
	_ok(is_instance_valid(rob) and Vanish.is_vanishing(rob), "trash/the robot is still on its way out (the window the pieces followed it in)")
	_ok(tray.mode == RobPiece.FREE and not tray.freeze, "trash/the tray is set loose as the robot starts to go, not when it is freed",
		"mode %s, frozen %s" % [RobPiece.MODE_NAMES[tray.mode], tray.freeze])
	_ok(tray.global_position.y > tray_y - 0.05 and pad.global_position.y > pad_y - 0.05,
		"trash/the tray and its pad stay in the room (they sank through the floor with the robot)",
		"tray %+.0f mm, pad %+.0f mm" % [(tray.global_position.y - tray_y) * 1000.0, (pad.global_position.y - pad_y) * 1000.0])
	_ok(absf(pad.global_basis.get_scale().x - 1.0) < 0.01, "trash/the pad keeps its size (it took the shrinking robot's scale)",
		"scale %.3f" % pad.global_basis.get_scale().x)
	await _wait(20)
	_ok(not is_instance_valid(rob) or not rob.is_inside_tree(), "trash/the robot is gone")
	_ok(is_instance_valid(pad) and pad.global_position.y > -0.02, "trash/the pad is above the floor after the robot is gone",
		"y %.3f" % pad.global_position.y)
	# The tray itself deleted with a pad in it: the pad is let go as the tray starts to go.
	var lone := RobSets.make("rob_gyro_tray", {}) as RobGyroTray
	_add(lone, Vector3(1.0, 0.2, 1.0))
	lone.freeze = true
	var pad2 := _add(NES_PAD_SCENE.instantiate() as Node3D, Vector3(1.0, 0.4, 1.0)) as AnimatedController
	await _wait(4)
	lone.stand_pad(pad2)
	await _wait(3)
	var pad2_y := pad2.global_position.y
	Trash.delete_with_dependents(lone)
	await _wait(10)
	_ok(lone.standing_pad() == null and not pad2.freeze and pad2.global_position.y > pad2_y - 0.15,
		"trash/the tray deleted with a pad in it lets the pad go at once (it was dragged down with the tray)",
		"standing %s, frozen %s, pad %+.0f mm" % [lone.standing_pad() != null, pad2.freeze, (pad2.global_position.y - pad2_y) * 1000.0])


func _group_fits() -> void:
	_floor()
	var rob := _robot()
	await _wait(2)
	_ok(RobSets.fits_on("rob_gyro_set", rob) and RobSets.fits_on("rob_block_set_hvc", rob),
		"fits/a bare robot takes either set")
	_ok(not RobSets.fits_on("rob_gyro_set", null) and not RobSets.fits_on("nes_controller", rob),
		"fits/no robot, or a token that is no set: no")
	var placed := RobSets.spawn("rob_gyro_set", self, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.3)))
	for p: RobPiece in placed:
		_spawned.append(p)
	await _wait(4)
	_ok(not RobSets.fits_on("rob_gyro_set", rob) and not RobSets.fits_on("rob_block_set", rob),
		"fits/a robot wearing the Gyro Set takes neither set (the tile said it would and the set was laid out beside it)")
	# What the set would have done, to hold the rule to spawn's: a second one keys nothing.
	var second := RobSets.spawn("rob_block_set", self, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.3)))
	var keyed := 0
	for p: RobPiece in second:
		_spawned.append(p)
		if p.mode == RobPiece.KEYED or p.mode == RobPiece.ON_HAND:
			keyed += 1
	_ok(keyed == 0, "fits/and indeed a Block Set spawned then goes on in no part", "%d pieces went on" % keyed)
	# Each piece alone is enough to say no: set every one loose but one.
	for keep: RobPiece in placed:
		if not (keep is RobGyroSpinner or keep is RobHandAttachment):
			continue
		for p: RobPiece in placed:
			if p.mode != RobPiece.FREE:
				p._set_free(true)
		await _wait(2)
		_ok(RobSets.fits_on("rob_gyro_set", rob), "fits/everything set loose: it fits again (%s next)" % keep.name)
		if keep is RobGyroSpinner:
			keep.key_into(rob, 1)
		else:
			(keep as RobHandAttachment).attach_to(rob)
		await _wait(2)
		_ok(not RobSets.fits_on("rob_gyro_set", rob), "fits/%s alone on the robot: no" % keep.name)
