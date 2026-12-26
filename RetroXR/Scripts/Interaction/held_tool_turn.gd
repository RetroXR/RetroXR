## HeldToolTurn — the holding hand's thumbstick turns a held poking tool (a stylus, the Pico's pen) in the hand, slowly,
## about the middle of the hold: up swings the tip forward, down back, left and right to the sides. Where it is left is
## kept (AppPrefs.stylus_tilt and stylus_turn, one hold for every such tool) and is how the next one is taken; OPTIONS >
## General shows both and sets them too, live on a tool in the hand.
##
## The stick is the tool's while a hand holds it, so it neither walks nor turns the player (LocomotionManager), nor is
## it the push-out gesture's (the tool answers wants_ray_handoff). Over a menu's panel it goes on scrolling the panel.
## Only where the tool lies down the controller's handle: with no grip pose there is no hold to turn (Stylus).
class_name HeldToolTurn
extends Node

## At full stick, in degrees a second.
const SPEED := 40.0
const DEADZONE := 0.25
const HINT_ROW := &"turn_in_hand"

var _tool: XRToolsPickable = null
## The controller whose hand it lies in, or null.
var hand: XRController3D = null
var _tilt := 0.0
var _turn := 0.0
var _unsaved := false
var _locomotion: LocomotionManager = null


## Put one on `tool` (once, from its _ready). The tool has `aim_hold(pickup, quiet) -> XRToolsGrabPoint`.
static func attach(tool: XRToolsPickable) -> HeldToolTurn:
	var turn := HeldToolTurn.new()
	turn.name = "HeldToolTurn"
	turn._tool = tool
	tool.add_child(turn)
	return turn


## How far `stick` turns the hold in `delta` seconds: (turn, tilt) in degrees. The turn is kept as the RIGHT hand's, so
## the left hand holds the mirror of it, and its stick still moves the tip the way it is pushed.
static func step(stick: Vector2, delta: float, left: bool) -> Vector2:
	var push := stick.length()
	if push < DEADZONE:
		return Vector2.ZERO
	var rate := clampf((push - DEADZONE) / (1.0 - DEADZONE), 0.0, 1.0) * SPEED * delta
	var out := stick / push * rate
	return Vector2(-out.x if left else out.x, out.y)


func _process(delta: float) -> void:
	var now := _holding_hand()
	if now != hand:
		_change_hand(now)
	if hand == null:
		return
	var by := Vector2.ZERO if _over_panel(hand) else step(hand.get_vector2("primary"), delta, hand.tracker == &"left_hand")
	if by != Vector2.ZERO:
		AppPrefs.set_stylus_hold(AppPrefs.stylus_tilt + by.y, AppPrefs.stylus_turn + by.x)
		_unsaved = true
		HeldHint.note_turned_on(_tool, HINT_ROW, deg_to_rad(by.length()))
	else:
		_save()
	if _tilt != AppPrefs.stylus_tilt or _turn != AppPrefs.stylus_turn:
		_aim()


func _exit_tree() -> void:
	_change_hand(null)


## The hand it lies in by its hand hold: not a cradle, a laser's end, or a desktop hand.
func _holding_hand() -> XRController3D:
	if not is_instance_valid(_tool) or not _tool.is_picked_up():
		return null
	var grab: Variant = VrHold.grab_driver(_tool).primary
	if not is_instance_valid(grab.pickup) or not is_instance_valid(grab.point):
		return null
	return grab.controller as XRController3D


func _change_hand(now: XRController3D) -> void:
	_save()
	hand = now
	_tilt = AppPrefs.stylus_tilt
	_turn = AppPrefs.stylus_turn
	if _locomotion == null and hand != null:
		_locomotion = SceneServices.locomotion(self) as LocomotionManager
	if is_instance_valid(_locomotion):
		var key := VrHold.vr_block_owner(_tool)
		_locomotion.set_block(key, LocomotionManager.CHANNEL_LEFT, hand != null and hand.tracker == &"left_hand")
		_locomotion.set_block(key, LocomotionManager.CHANNEL_RIGHT, hand != null and hand.tracker == &"right_hand")


## Once, when the stick comes back to rest: a save is the whole file.
func _save() -> void:
	if not _unsaved:
		return
	_unsaved = false
	var kept := AppPrefs.save_prefs()
	print("[Stylus] held at tilt %.0f, turn %.0f degrees%s" % [AppPrefs.stylus_tilt, AppPrefs.stylus_turn,
		"" if kept else " (NOT saved)"])


## Move the tool in the hand to the hold as it is now.
func _aim() -> void:
	_tilt = AppPrefs.stylus_tilt
	_turn = AppPrefs.stylus_turn
	var grab: Variant = VrHold.grab_driver(_tool).primary
	var point: XRToolsGrabPoint = _tool.call("aim_hold", grab.pickup, true)
	# The grab took the point's transform when it began, and the driver reads the grab's.
	grab.transform = point.transform


## Whether this hand's laser is on a menu's panel, where the stick scrolls.
static func _over_panel(ctrl: XRController3D) -> bool:
	for child: Node in ctrl.get_children():
		var pointer := child as XRToolsFunctionPointer
		if pointer == null or not pointer.enabled:
			continue
		var node: Node = pointer.last_target if is_instance_valid(pointer.last_target) else null
		while node != null:
			if node is XRToolsViewport2DIn3D:
				return true
			node = node.get_parent()
	return false
