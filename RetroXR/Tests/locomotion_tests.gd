## locomotion_tests — who is allowed to stop the player walking, and when they
## get it back.
##
## LocomotionManager gates the two thumbsticks and the desktop movers behind a
## set of BLOCKS, and a block is held under an owner KEY. Everything here turns
## on one property of that design: a block is stored and erased by key, so two
## holders that pick the same key are one holder as far as this class is
## concerned. Put one down and the other's claim goes with it.
##
## That is not hypothetical. HandheldInput blocked under the literal
## &"handheld_hold" while every sibling derived a per-instance key from
## VrHold — and a room can hold several handhelds, which is the whole premise
## of a link cable. Setting one down freed the hand still holding the other.
##
## The failure is also the worst shape a bug can have here: the player is
## standing in a headset, holding something, and the floor stops responding —
## or starts responding while they hold something that should have pinned them.
## There is nothing on screen to say why, and no log line either.
##
##   "$godot" --headless --path RetroXR res://Tests/locomotion_tests.tscn
extends "res://Tests/test_suite.gd"

## Cases in this file, NOT counting the guard below -- it is checked before
## it has recorded itself.
##
## A case that never RAN is not a case that passed. GDScript has no
## try/catch, so one bad index aborts the function it is in and every case
## after it simply never prints, leaving a green run that checked less than
## it claims. card_tests records finding this the hard way; mutation-testing
## cores_data_tests found it again.
const EXPECTED_CASES := 32


func _ready() -> void:
	suite_tag = "locomotion"
	get_tree().create_timer(30.0).timeout.connect(func() -> void:
		push_error("[locomotion] TIMEOUT")
		get_tree().quit(1))

	_group_blocks()
	_group_owner_keys()
	_group_ray_grab()
	await _group_panel_typing()

	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")

	_finish()


# Closing a 3D panel leaves its 2D scene mounted, including any focused field.
func _group_panel_typing() -> void:
	var manager := _manager()
	manager.name = "LocomotionManager"
	var panel := preload("res://addons/godot-xr-tools/objects/viewport_2d_in_3d.tscn").instantiate() as Node3D
	add_child(panel)
	var field := LineEdit.new()
	panel.get_node("Viewport").add_child(field)
	field.grab_focus()
	field.edit()
	await get_tree().process_frame
	var key := InputEventKey.new()
	key.keycode = KEY_W
	key.physical_keycode = KEY_W
	key.unicode = "w".unicode_at(0)
	key.pressed = true
	get_viewport().push_input(key)
	_ok(field.text == "w" and manager.is_blocked(LocomotionManager.CHANNEL_DESKTOP_MOVE),
		"typing/a visible field receives W and blocks walking")
	panel.hide()
	_ok(not field.has_focus() and not manager.is_blocked(LocomotionManager.CHANNEL_DESKTOP_MOVE),
		"typing/closing the panel immediately releases walking")
	get_viewport().push_input(key)
	_ok(field.text == "w", "typing/walking with the panel closed leaves the field alone")
	panel.show()
	get_viewport().push_input(key)
	_ok(field.text == "w" and not field.has_focus(), "typing/reopening preserves the text and leaves focus clear")
	field.grab_focus()
	field.edit()
	get_viewport().push_input(key)
	_ok(field.text == "ww", "typing/the player can select the field and type again")
	field.release_focus()
	await get_tree().process_frame
	panel.queue_free()
	manager.queue_free()


## A manager with no providers wired. _apply() walks null members and is a no-op,
## which is what lets the block bookkeeping be tested without an XR rig.
func _manager() -> LocomotionManager:
	var m := LocomotionManager.new()
	add_child(m)
	return m


# ── blocks/ ───────────────────────────────────────────────────────────────────

func _group_blocks() -> void:
	var m := _manager()

	_ok(not m.is_blocked(LocomotionManager.CHANNEL_LEFT), "blocks/nothing blocks a fresh manager")

	m.set_block(&"a", LocomotionManager.CHANNEL_LEFT, true)
	_ok(m.is_blocked(LocomotionManager.CHANNEL_LEFT), "blocks/one owner blocks its channel")
	_ok(not m.is_blocked(LocomotionManager.CHANNEL_RIGHT),
		"blocks/and only its channel")

	# THE case. Two holders, one hand each on the same channel: the second
	# releasing must not free a channel the first is still holding.
	m.set_block(&"b", LocomotionManager.CHANNEL_LEFT, true)
	m.set_block(&"b", LocomotionManager.CHANNEL_LEFT, false)
	_ok(m.is_blocked(LocomotionManager.CHANNEL_LEFT),
		"blocks/one owner releasing leaves another owner's block standing")

	m.set_block(&"a", LocomotionManager.CHANNEL_LEFT, false)
	_ok(not m.is_blocked(LocomotionManager.CHANNEL_LEFT),
		"blocks/the last owner releasing frees the channel")

	# Setting the same block twice must not need two releases: the pickup path
	# calls _update_locomotion_block on every state change, not only on changes.
	m.set_block(&"a", LocomotionManager.CHANNEL_RIGHT, true)
	m.set_block(&"a", LocomotionManager.CHANNEL_RIGHT, true)
	m.set_block(&"a", LocomotionManager.CHANNEL_RIGHT, false)
	_ok(not m.is_blocked(LocomotionManager.CHANNEL_RIGHT),
		"blocks/blocking twice still takes one release")

	# CHANNEL_ALL is both sticks, not a third set.
	m.set_block(&"c", LocomotionManager.CHANNEL_ALL, true)
	_ok(m.is_blocked(LocomotionManager.CHANNEL_LEFT)
		and m.is_blocked(LocomotionManager.CHANNEL_RIGHT),
		"blocks/ALL takes both sticks")
	_ok(m.is_blocked(LocomotionManager.CHANNEL_ALL), "blocks/and reads back as blocked")
	m.set_block(&"c", LocomotionManager.CHANNEL_ALL, false)
	_ok(not m.is_blocked(LocomotionManager.CHANNEL_ALL), "blocks/ALL releases both")

	# The desktop channel is its own: a hand block must not gate WASD, and a
	# desktop block must not gate a stick.
	m.set_block(&"d", LocomotionManager.CHANNEL_LEFT, true)
	_ok(not m.is_blocked(LocomotionManager.CHANNEL_DESKTOP_MOVE),
		"blocks/a hand block does not stop the keyboard")
	m.set_block(&"d", LocomotionManager.CHANNEL_LEFT, false)
	m.set_block(&"d", LocomotionManager.CHANNEL_DESKTOP_MOVE, true)
	_ok(not m.is_blocked(LocomotionManager.CHANNEL_ALL),
		"blocks/a desktop block does not stop the sticks")

	# clear_owner is the teardown path: an object freed mid-hold never reaches
	# its own release, and a block left behind is a hand that never walks again.
	m.set_block(&"d", LocomotionManager.CHANNEL_ALL, true)
	m.set_block(&"e", LocomotionManager.CHANNEL_LEFT, true)
	m.clear_owner(&"d")
	_ok(not m.is_blocked(LocomotionManager.CHANNEL_RIGHT),
		"blocks/clear_owner drops that owner on every channel")
	_ok(not m.is_blocked(LocomotionManager.CHANNEL_DESKTOP_MOVE),
		"blocks/including the desktop one")
	_ok(m.is_blocked(LocomotionManager.CHANNEL_LEFT),
		"blocks/clear_owner leaves every other owner alone")

	m.clear_owner(&"e")
	m.clear_owner(&"e")
	_ok(not m.is_blocked(LocomotionManager.CHANNEL_ALL),
		"blocks/clearing an owner twice is harmless")

	# An unknown channel warns and changes nothing rather than blocking a
	# channel the caller did not name.
	m.set_block(&"f", &"not_a_channel", true)
	_ok(not m.is_blocked(LocomotionManager.CHANNEL_ALL),
		"blocks/an unknown channel blocks nothing")
	_ok(not m.is_blocked(&"not_a_channel"), "blocks/and never reads back as blocked")

	m.queue_free()


# ── owners/ ───────────────────────────────────────────────────────────────────

## The keys themselves, which is where the handheld bug actually lived.
func _group_owner_keys() -> void:
	var a := Node.new()
	var b := Node.new()
	add_child(a)
	add_child(b)

	_ok(VrHold.vr_block_owner(a) != VrHold.vr_block_owner(b),
		"owners/two objects never share a VR key")
	_eq(VrHold.vr_block_owner(a), VrHold.vr_block_owner(a),
		"owners/the same object always gets the same key")
	_ok(VrHold.vr_block_owner(a) != VrHold.desktop_block_owner(a),
		"owners/one object's VR and desktop keys differ")
	# Kept apart so releasing a desktop hold cannot clear a VR block still
	# wanted — the two are taken and given back at different moments.
	_ok(VrHold.desktop_block_owner(a) != VrHold.desktop_block_owner(b),
		"owners/two objects never share a desktop key")

	# The whole point, end to end: two holders of the same KIND, blocking the
	# same hand, are still two owners.
	var m := _manager()
	m.set_block(VrHold.vr_block_owner(a), LocomotionManager.CHANNEL_LEFT, true)
	m.set_block(VrHold.vr_block_owner(b), LocomotionManager.CHANNEL_LEFT, true)
	m.set_block(VrHold.vr_block_owner(b), LocomotionManager.CHANNEL_LEFT, false)
	_ok(m.is_blocked(LocomotionManager.CHANNEL_LEFT),
		"owners/putting one handheld down does not free the hand holding the other")
	m.set_block(VrHold.vr_block_owner(a), LocomotionManager.CHANNEL_LEFT, false)
	_ok(not m.is_blocked(LocomotionManager.CHANNEL_LEFT),
		"owners/putting both down frees the hand")

	m.queue_free()
	a.queue_free()
	b.queue_free()


# ── ray_grab/ ─────────────────────────────────────────────────────────────────

## A laser grab blocks every stick while it holds. When the held object was freed while held (a room change, a mod
## reload, a despawn), the block used to stay for good: the pickup's physics step only ran its "object gone" branch
## for a VALID object, and letting go of the grip returned early on an invalid one. A player's walk and turn both died
## until a restart.
func _group_ray_grab() -> void:
	var m := _manager()
	var pickup := XRToolsFunctionPickup.new()
	pickup._locomotion_manager = m
	pickup._set_ray_loco_block(true)
	var held := XRToolsPickable.new()
	pickup._ray_grab_object = held
	_ok(m.is_blocked(LocomotionManager.CHANNEL_LEFT) and m.is_blocked(LocomotionManager.CHANNEL_RIGHT),
		"ray_grab/a laser grab blocks both sticks")
	held.free()
	pickup._physics_process(1.0 / 72.0)
	_ok(not m.is_blocked(LocomotionManager.CHANNEL_ALL), "ray_grab/the held object freed: the next physics step frees the sticks")

	# And letting go of the grip after the object is gone frees them too.
	pickup._set_ray_loco_block(true)
	var held2 := XRToolsPickable.new()
	pickup._ray_grab_object = held2
	held2.free()
	pickup._end_ray_grab()
	_ok(not m.is_blocked(LocomotionManager.CHANNEL_ALL), "ray_grab/the grip let go of a freed object: the sticks are free")

	# The handoff to a hand of an object already gone frees them as well.
	pickup._set_ray_loco_block(true)
	var held3 := XRToolsPickable.new()
	pickup._ray_grab_object = held3
	held3.free()
	pickup._release_ray_for_transfer()
	_ok(not m.is_blocked(LocomotionManager.CHANNEL_ALL), "ray_grab/a handoff of a freed object: the sticks are free")
	pickup.free()
	m.queue_free()
