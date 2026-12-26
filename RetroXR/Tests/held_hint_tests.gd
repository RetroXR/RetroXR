## held_hint_tests — every held-object tip counts the use of what it teaches, and is gone after three.
##
##   "$godot" --headless --path RetroXR res://Tests/held_hint_tests.tscn
##
## Tips nothing counted stayed on every grab for ever: four lines over anything a laser took (2026-12-25).
##
## scan/     every row a script declares is counted by some script (note_used / note_on / note_turned_on).
## turn/     the free hand's stick, through the real pickup: a brush is no use, a turn is one a hold, a roll is the
##           roll's, and after three holds the tip is not shown.
## transfer/ a catch and a push-out are uses of their rows.
## floor/    the footprint's modifier, held, is one; tapped it is not; a headset's and a desktop's are counted apart.
## desktop/  the mouse's turn and roll.
## cards/    the VMU's and the PocketStation's buttons.
## pen/      the holding hand's stick on the Pico pen's row.
extends "res://Tests/test_suite.gd"

const PICKUP_SCENE := preload("res://addons/godot-xr-tools/functions/function_pickup.tscn")
const VMU_SCENE := "res://Scenes/Objects/controllers/dreamcast/vmu_card.tscn"

## Where rows are declared under ids made at run time, and what counts them instead.
const SCAN_SKIP := {
	"res://Scripts/Data/systems/arcade_prompts.gd": "ArcadeControlModule._say counts each verb row as it is said, and never a game's own",
	"res://Scripts/Objects/arcade/arcade_input.gd": "the pedal rows, counted through _cover_row_id",
}
## Rows that are not tips: HeldHint.warm's throwaway panel.
const SCAN_NOT_TIPS := ["&\"warm_vr\"", "&\"warm_desktop\""]
## Rows carried from one array to another, whose ids are declared (and found) where the array is written.
const SCAN_CARRIED := ["row[0]"]

## A laser hand for RayFloorPreview: what is on the ray and whether the modifier is down.
class RaySource extends Node3D:
	var target: RigidBody3D = null
	var modifier := false
	func floor_preview_target() -> RigidBody3D: return target
	func floor_preview_modifier() -> bool: return modifier
	func is_ray_grabbing() -> bool: return target != null

## The desktop's: no is_ray_grabbing, and a pivot that holds.
class DeskSource extends Node3D:
	var target: RigidBody3D = null
	var modifier := false
	var _hand_pivot: Node3D = null
	func floor_preview_target() -> RigidBody3D: return target
	func floor_preview_modifier() -> bool: return modifier

## A card with a game running, for VmuInput: what reached the game, and what was said to be a hand's.
class CardStub extends Node3D:
	var poked := 0
	var inputs: Array[int] = []
	var noted: Array[int] = []
	func is_running_standalone() -> bool: return true
	func poke_mask() -> int: return poked
	func set_input(mask: int) -> void: inputs.append(mask)
	func note_hand_buttons(mask: int) -> void: noted.append(mask)

var _saved_uses: Dictionary = {}
var _saved_show := true


func _ready() -> void:
	suite_tag = "hint"
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		print("[hint] TIMED OUT")
		get_tree().quit(1))
	# Counted in memory, and put back: the counts are the player's.
	HeldHint.persist_uses = false
	_saved_uses = AppPrefs.hint_uses.duplicate()
	_saved_show = AppPrefs.show_hints
	AppPrefs.show_hints = true
	_scan()
	await _turn()
	_transfer()
	_floor()
	_desktop()
	_cards()
	_pen()
	AppPrefs.hint_uses = _saved_uses
	AppPrefs.show_hints = _saved_show
	_finish()


func _uses(id: String) -> int:
	return int(AppPrefs.hint_uses.get(id, 0))


func _thing() -> XRToolsPickable:
	var obj := XRToolsPickable.new()
	obj.gravity_scale = 0.0
	obj.freeze = true
	add_child(obj)
	return obj


## The ids the hint would draw if the thing were taken now.
func _due(obj: Node, platform: int) -> Array:
	var ids: Array = []
	for row: Array in (obj.get_node("HeldHint") as HeldHint)._due_rows(platform, HeldHint.WHEN_HELD):
		ids.append(row[0])
	return ids


# ── scan ─────────────────────────────────────────────────────────────────────

func _scan() -> void:
	# add_row(<id>, X.PLATFORM_... and a row written as an array: [<id>, X.PLATFORM_...
	var declared := RegEx.create_from_string("(?:add_row\\(|\\[)\\s*(&\"\\w+\"|[\\w.]+(?:\\[0\\])?)\\s*,\\s*(?:\\w+\\.)?PLATFORM_")
	var counted := RegEx.create_from_string("(?:note_used|note_on|note_turned|note_turned_on)\\(([^\\n]*)")
	var token := RegEx.create_from_string("&\"\\w+\"|\\b[\\w.]+\\b")
	var rows := {}
	var uses := {}
	for path in _scripts("res://Scripts"):
		var src := FileAccess.get_file_as_string(path)
		for m in counted.search_all(src):
			for t in token.search_all(m.get_string(1)):
				uses[_last(t.get_string())] = true
		if SCAN_SKIP.has(path):
			continue
		for m in declared.search_all(src):
			var id := m.get_string(1)
			if id not in SCAN_NOT_TIPS and id not in SCAN_CARRIED:
				rows[_last(id)] = path
	_ok(rows.size() >= 25, "scan/the rows are found", "%d: %s" % [rows.size(), ", ".join(rows.keys())])
	var never: Array[String] = []
	for id: String in rows:
		if not uses.has(id):
			never.append("%s (%s)" % [id, rows[id]])
	_ok(never.is_empty(), "scan/each one is counted where its verb is done, or it never goes away",
		"nothing counts: %s. Call HeldHint.note_used / note_on / note_turned_on there" % ", ".join(never))


## A constant by its own name, whichever class it was reached through.
func _last(id: String) -> String:
	return id if id.begins_with("&") else id.get_slice(".", id.get_slice_count(".") - 1)


func _scripts(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(d)))
	return out


# ── turn ─────────────────────────────────────────────────────────────────────

func _turn() -> void:
	AppPrefs.hint_uses = {}
	var origin := XROrigin3D.new()
	add_child(origin)
	var trackers: Array[XRControllerTracker] = []
	var hands: Array[XRController3D] = []
	for side: StringName in [&"right_hand", &"left_hand"]:
		var tracker := XRControllerTracker.new()
		tracker.name = side
		XRServer.add_tracker(tracker)
		trackers.append(tracker)
		var ctrl := XRController3D.new()
		ctrl.tracker = side
		ctrl.pose = &"default"
		origin.add_child(ctrl)
		hands.append(ctrl)
		tracker.set_pose(&"default", Transform3D.IDENTITY, Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
	var pickup := PICKUP_SCENE.instantiate() as XRToolsFunctionPickup
	hands[0].add_child(pickup)
	# Driven by hand below, a frame at a time.
	pickup.set_process(false)
	pickup.set_physics_process(false)
	await get_tree().process_frame
	pickup._ray_grab_other_controller = hands[1]
	var free_hand := trackers[1]
	var obj := _thing()
	var take := func() -> void:
		pickup._ray_grab_object = obj
		pickup._ray_grab_basis = Basis.IDENTITY
		pickup.has_picked_up.emit(obj)
	# `frames` of the stick at `stick`, a 90th of a second each.
	var push := func(stick: Vector2, grip: float, frames: int) -> void:
		free_hand.set_input(&"primary", stick)
		free_hand.set_input(&"grip", grip)
		for i in frames:
			pickup._compute_ray_grab_rotation(1.0 / 90.0)
		free_hand.set_input(&"primary", Vector2.ZERO)
		free_hand.set_input(&"grip", 0.0)

	take.call()
	var due := _due(obj, HeldHint.PLATFORM_VR)
	_ok(&"rotate_yaw_vr" in due and &"rotate_roll_vr" in due and &"catch_from_ray" in due,
		"turn/a new player's laser grab shows the turn and catch tips", str(due))
	push.call(Vector2(0.0, 1.0), 1.0, 90)
	_ok(AppPrefs.hint_uses.is_empty(), "turn/tipping it with the grip squeezed is neither a roll nor the plain turn", str(AppPrefs.hint_uses))
	push.call(Vector2(1.0, 0.0), 0.0, 2)
	_eq(_uses("rotate_yaw_vr"), 0, "turn/a brush of the stick is no use")
	push.call(Vector2(1.0, 0.0), 0.0, 90)
	_eq(_uses("rotate_yaw_vr"), 1, "turn/a second of it is one, however far it goes")
	_eq(_uses("rotate_roll_vr"), 0, "turn/and none of the roll's")
	push.call(Vector2(1.0, 0.0), 1.0, 90)
	_eq(_uses("rotate_roll_vr"), 1, "turn/leaning it over with the grip squeezed is")
	for i in 2:
		take.call()
		push.call(Vector2(0.0, 1.0), 0.0, 90)
	_eq(_uses("rotate_yaw_vr"), HeldHint.LEARNED_AFTER, "turn/three holds teach it, pitch as well as yaw")
	take.call()
	due = _due(obj, HeldHint.PLATFORM_VR)
	_ok(&"rotate_yaw_vr" not in due and &"rotate_roll_vr" in due, "turn/its tip is gone and the roll's, used once, is not", str(due))
	var other := _thing()
	pickup._ray_grab_object = other
	pickup.has_picked_up.emit(other)
	_ok(&"rotate_yaw_vr" not in _due(other, HeldHint.PLATFORM_VR), "turn/nor is it on anything else")
	_ok(_uses("rotate_yaw") == 0, "turn/the mouse's is still to be learned")

	pickup._ray_grab_object = null
	for tracker in trackers:
		XRServer.remove_tracker(tracker)
	origin.free()
	obj.free()
	other.free()


# ── transfer ─────────────────────────────────────────────────────────────────

func _transfer() -> void:
	AppPrefs.hint_uses = {}
	var pickup := XRToolsFunctionPickup.new()
	add_child(pickup)
	pickup.set_process(false)
	pickup.set_physics_process(false)
	var obj := _thing()
	pickup._ray_grab_object = obj
	pickup.has_picked_up.emit(obj)
	for n in HeldHint.LEARNED_AFTER:
		pickup._ray_grab_object = null
		pickup.has_transferred.emit(obj, false)
		_ok(_uses("catch_from_ray") == n + 1 and _uses("push_to_ray") == n, "transfer/catch %d counts as one" % (n + 1), str(AppPrefs.hint_uses))
		if n == 0:
			_ok(&"push_to_ray" in _due(obj, HeldHint.PLATFORM_VR), "transfer/in the hand, the way back out is shown")
		pickup._ray_grab_object = obj
		pickup.has_transferred.emit(obj, true)
		_eq(_uses("push_to_ray"), n + 1, "transfer/push-out %d counts as one" % (n + 1))
	_ok(&"catch_from_ray" not in _due(obj, HeldHint.PLATFORM_VR), "transfer/three catches and its tip is gone")
	pickup._ray_grab_object = null
	pickup.has_transferred.emit(obj, false)
	_ok(&"push_to_ray" not in _due(obj, HeldHint.PLATFORM_VR), "transfer/three push-outs and its tip is gone")
	pickup.free()
	obj.free()


# ── floor ────────────────────────────────────────────────────────────────────

func _floor() -> void:
	AppPrefs.hint_uses = {}
	var pivot := Node3D.new()
	pivot.add_to_group("desktop_hand")
	add_child(pivot)
	for vr: bool in [true, false]:
		var id := "ray_floor_vr" if vr else "ray_floor"
		var where := "headset" if vr else "desktop"
		var platform := HeldHint.PLATFORM_VR if vr else HeldHint.PLATFORM_DESKTOP
		var src: Node3D = RaySource.new() if vr else DeskSource.new()
		if not vr:
			src.set("_hand_pivot", pivot)
		add_child(src)
		var preview := RayFloorPreview.new()
		preview.source = src
		src.add_child(preview)
		preview.set_physics_process(false)
		var obj := _thing()
		var hold := func(on: bool, seconds: float) -> void:
			src.set("modifier", on)
			for i in int(round(seconds * 90.0)):
				preview._physics_process(1.0 / 90.0)
		src.set("target", obj)
		hold.call(false, 0.1)
		_ok(StringName(id) in _due(obj, platform), "floor/%s: the footprint's tip is shown" % where)
		hold.call(true, 0.1)
		hold.call(false, 0.1)
		_eq(_uses(id), 0, "floor/%s: a tap of the modifier is no use" % where)
		hold.call(true, 1.0)
		_eq(_uses(id), 1, "floor/%s: held, it is one" % where)
		for i in 2:
			src.set("target", null)
			hold.call(false, 0.1)
			src.set("target", obj)
			hold.call(true, 0.5)
		_eq(_uses(id), HeldHint.LEARNED_AFTER, "floor/%s: one a hold" % where)
		_ok(StringName(id) not in _due(obj, platform), "floor/%s: three and its tip is gone" % where)
		if vr:
			_eq(_uses("ray_floor"), 0, "floor/the desktop's key is still to be learned")
		src.free()
		obj.free()
	pivot.free()


# ── desktop ──────────────────────────────────────────────────────────────────

func _desktop() -> void:
	AppPrefs.hint_uses = {}
	var pivot := Node3D.new()
	pivot.add_to_group("desktop_hand")
	add_child(pivot)
	var pickup := DesktopPickup.new()   # never in the tree: only its turn is asked for
	var obj := _thing()
	var hint := HeldHint.for_node(obj)
	hint.add_row(&"rotate_yaw", HeldHint.PLATFORM_DESKTOP, ["mouse_scroll_outline"], "Turn", HeldHint.WHEN_HELD)
	hint.add_row(&"rotate_roll", HeldHint.PLATFORM_DESKTOP, ["mouse_scroll_outline"], "Roll", HeldHint.WHEN_HELD)
	pickup._held_object = obj
	pickup._hand_hold = true
	var drag := func(by: Vector2, shift: bool) -> void:
		var ev := InputEventMouseMotion.new()
		ev.relative = by
		ev.shift_pressed = shift
		pickup._turn_held(ev)
	var far := HeldHint.TURN_USED / DesktopPickup.ROT_SENSITIVITY + 1.0
	hint.on_grabbed(pivot)
	drag.call(Vector2(3.0, 0.0), false)
	_eq(_uses("rotate_yaw"), 0, "desktop/a few pixels are no use")
	drag.call(Vector2(0.0, -far), false)
	_ok(_uses("rotate_yaw") == 1 and _uses("rotate_roll") == 0, "desktop/a drag is one, up or down as well", str(AppPrefs.hint_uses))
	drag.call(Vector2(0.0, far), true)
	_eq(_uses("rotate_roll"), 0, "desktop/tipping it with Shift is not a roll")
	drag.call(Vector2(-far, 0.0), true)
	_eq(_uses("rotate_roll"), 1, "desktop/leaning it over with Shift is, to the left as to the right")
	for i in 2:
		hint.on_grabbed(pivot)
		drag.call(Vector2(far, 0.0), false)
	var due := _due(obj, HeldHint.PLATFORM_DESKTOP)
	_ok(&"rotate_yaw" not in due and &"rotate_roll" in due, "desktop/three holds and its tip is gone, the roll's is not", str(due))
	_eq(_uses("rotate_yaw_vr"), 0, "desktop/the headset's stick is still to be learned")
	pickup._held_object = null
	pickup.free()
	obj.free()
	pivot.free()


# ── cards ────────────────────────────────────────────────────────────────────

func _cards() -> void:
	AppPrefs.hint_uses = {}
	var a := 1 << ControllerBindings.JOYPAD_A
	var b := 1 << ControllerBindings.JOYPAD_B
	var mode := 1 << ControllerBindings.JOYPAD_START
	var card: Node3D = (load(VMU_SCENE) as PackedScene).instantiate()
	card.set("freeze", true)
	add_child(card)
	var hint := card.get_node("HeldHint") as HeldHint
	# As _boot declares them once a game runs.
	hint.add_row(&"vmu_ab", HeldHint.PLATFORM_VR, ["quest_button_a_outline"], "A and B")
	hint.add_row(&"vmu_mode", HeldHint.PLATFORM_VR, ["quest_stick_{s}_press"], "MODE")
	card.call("note_hand_buttons", a)
	_eq(_uses("vmu_ab"), 0, "cards/a tip never shown teaches nothing")
	hint.on_grabbed(null)
	card.call("note_hand_buttons", 1 << ControllerBindings.JOYPAD_UP)
	_ok(AppPrefs.hint_uses.is_empty(), "cards/the d-pad is not A and B", str(AppPrefs.hint_uses))
	card.call("note_hand_buttons", b)
	card.call("note_hand_buttons", a)
	_ok(_uses("vmu_ab") == 1 and _uses("vmu_mode") == 0, "cards/B or A is a use of their tip, once a hold", str(AppPrefs.hint_uses))
	card.call("note_hand_buttons", mode)
	_eq(_uses("vmu_mode"), 1, "cards/MODE is one of its own")
	card.free()

	var unit := PocketStation.new()
	unit._hint = HeldHint.attach(unit, true)
	unit._hint._ever_shown["pocketstation_a"] = true
	unit.note_hand_buttons(b)
	_eq(_uses("pocketstation_a"), 0, "cards/the PocketStation's tip is about A alone")
	unit.note_hand_buttons(a)
	_eq(_uses("pocketstation_a"), 1, "cards/and A is a use of it")
	unit.free()

	# What VmuInput says is a hand's: the buttons of the hand holding the card, never a fingertip on a cap.
	var origin := XROrigin3D.new()
	add_child(origin)
	var tracker := XRControllerTracker.new()
	tracker.name = &"right_hand"
	XRServer.add_tracker(tracker)
	var ctrl := XRController3D.new()
	ctrl.tracker = &"right_hand"
	ctrl.pose = &"default"
	origin.add_child(ctrl)
	var stub := CardStub.new()
	add_child(stub)
	var input := VmuInput.new()   # never in the tree: only its frame is asked for
	input._card = stub
	input._holders.append(ctrl)
	stub.poked = a
	input._process(0.011)
	_ok(stub.inputs == [a] and stub.noted.is_empty(), "cards/a cap pressed by a fingertip reaches the game and is no use of the tip", str(stub.noted))
	stub.poked = b
	tracker.set_input(&"ax_button", 1.0)
	input._process(0.011)
	input._process(0.011)
	_ok(stub.inputs == [a, a | b] and stub.noted == [a], "cards/the holding hand's A is one, said once and without the fingertip's", str(stub.noted))
	XRServer.remove_tracker(tracker)
	input.free()
	stub.free()
	origin.free()


# ── pen ──────────────────────────────────────────────────────────────────────

## The stick's own turn is stylus_tests' (HeldToolTurn.step); here that what it turns through is a use.
func _pen() -> void:
	AppPrefs.hint_uses = {}
	var pen := _thing()
	var hint := HeldHint.for_node(pen)
	hint.add_row(HeldToolTurn.HINT_ROW, HeldHint.PLATFORM_VR, ["quest_stick_{s}_press"], "Turn", HeldHint.WHEN_HELD)
	hint.on_grabbed(null)
	var id := String(HeldToolTurn.HINT_ROW)
	for i in 9:
		HeldHint.note_turned_on(pen, HeldToolTurn.HINT_ROW, deg_to_rad(HeldToolTurn.step(Vector2(1.0, 0.0), 1.0 / 90.0, false).length()))
	_eq(_uses(id), 0, "pen/a tenth of a second is no use")
	for i in 90:
		HeldHint.note_turned_on(pen, HeldToolTurn.HINT_ROW, deg_to_rad(HeldToolTurn.step(Vector2(1.0, 0.0), 1.0 / 90.0, false).length()))
	_eq(_uses(id), 1, "pen/a second at full stick is one")
	pen.free()
