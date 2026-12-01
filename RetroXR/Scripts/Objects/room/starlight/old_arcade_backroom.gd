## Behind the Starlight Arcade's STAFF ONLY door: the old arcade.
##
## RetroXR's first room (MainScene.tscn: a 10 x 10 m box, neon strips, four posters, a tiled ceiling) was retired
## for the Starlight Arcade on 2026-12-01. Its shell stands here instead, turned half round so its own doorway
## lines up with the back door: push the crash bar and the 30 degrees the door gives show the old room, lit, behind
## the new one. Nothing in it is spawned, saved or reachable (the door's void colliders still stand in the
## doorway), and make_scenes.py in RetroXR-models places it (backroom_tf).
##
## It costs nothing while the door is shut: the whole room is hidden, its lamps with it, and shown only while the
## door is off its latch or open. It is lit by its own lamps alone, on a render layer of its own (LAYER): theirs
## reach only it, and the Starlight's (starlight_set.gd, BACKROOM_LAYER) never reach it.
extends Node3D

const LAYER := 1 << 13
## Shown past this, or whenever the latch is off: the bar pushed in already parts the leaf from the frame.
const SHOW_DEG := 0.25

## The door it stands behind: a VRDoor (asked by method, so a set without one leaves the room hidden).
@export var door_path: NodePath

var _door: Node = null


func _ready() -> void:
	var meshes := 0
	for node: Node in find_children("*", "GeometryInstance3D", true, false):
		var gi := node as GeometryInstance3D
		gi.layers = LAYER
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		meshes += 1
	var lights := 0
	for node: Node in find_children("*", "Light3D", true, false):
		var l := node as Light3D
		l.light_cull_mask = LAYER
		l.shadow_enabled = false
		l.add_to_group("no_shadow")
		lights += 1
	visible = false
	print("[Starlight] the old arcade stands behind the staff door: %d meshes, %d lamps, layer %d" % [
		meshes, lights, LAYER])
	# The set builds the door in its own _ready; wait for it rather than count on sibling order.
	_hook_door.call_deferred()


func _hook_door() -> void:
	_door = get_node_or_null(door_path)
	if _door == null or not _door.has_signal("door_changed"):
		print("[Starlight] no staff door at %s: the old arcade stays hidden" % door_path)
		return
	_door.connect("door_changed", _on_door_changed)
	_on_door_changed(float(_door.call("get_angle_deg")), bool(_door.call("is_latched")))


func _on_door_changed(degrees: float, latched: bool) -> void:
	var show := degrees > SHOW_DEG or not latched
	if show == visible:
		return
	visible = show
	print("[Starlight] staff door %s (%.1f deg): the old arcade %s" % [
		"latched" if latched else "unlatched", degrees, "shown" if show else "hidden"])
