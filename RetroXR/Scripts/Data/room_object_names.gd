## RoomObjectNames -- every object in the room carries the name of what it is ("Super Famicom", "BS-X (English)",
## "Chrono Trigger"), not the one Godot makes up for a node nobody named ("@RigidBody3D@304395").
##
## Spawning, restoring a saved room, a console standing up its own leads, a case taking out its disc: dozens of
## places add things to the room, and most build them from a scene whose root has no name of its own. So the names
## are not given at those places but in one: SceneManager watches what enters the room (`watch`) and, a frame later,
## once the thing is ready and knows what it plays or shows, names every direct child of the room whose name is
## still a made-up one (`name_now`). A thing that already has a name (a fixture placed in the room's scene, a node a
## script named on purpose) is never renamed.
##
## The name is what the SCENE tab's Objects page calls the thing (`label_of`): the thing's own name for itself, else
## what it plays or shows, else its kind. Two of the same are "Super Famicom" and "Super Famicom 2". Nothing reads a
## spawned object by its name (a save refers to spawned peers by id, ScenePersistence._ref; netplay by id too), so the
## name is for people: the logs, the remote scene tree, a mod's report.
class_name RoomObjectNames
extends RefCounted

## What a node nobody named is called: "@RigidBody3D@42".
const MADE_UP_PREFIX := "@"


## Name the room's things as they come in, from now on. Once per tree; SceneManager calls it at startup.
static func watch(tree: SceneTree) -> void:
	if tree == null or tree.node_added.is_connected(_on_node_added):
		return
	tree.node_added.connect(_on_node_added)


## Every node added anywhere passes here, so this only looks at the cheapest thing first: is it a direct child of
## the room, with a made-up name? The naming waits a frame, for the thing's _ready and what its spawner set after it.
static func _on_node_added(node: Node) -> void:
	if not is_made_up(String(node.name)):
		return
	var tree := node.get_tree()
	if tree == null or tree.current_scene == null or node.get_parent() != tree.current_scene:
		return
	name_now.call_deferred(node)


static func is_made_up(node_name: String) -> bool:
	return node_name.begins_with(MADE_UP_PREFIX)


## Give `node` its name, if it still has a made-up one and is still in a parent. Public for tests.
static func name_now(node: Node) -> void:
	if not is_instance_valid(node) or node.is_queued_for_deletion() or not is_made_up(String(node.name)):
		return
	var parent := node.get_parent()
	if parent == null:
		return
	var wanted := label_of(node).validate_node_name().strip_edges()
	if wanted.is_empty() or is_made_up(wanted):
		return
	node.name = unique_among(parent, wanted, node)


## `wanted`, or "<wanted> 2", "<wanted> 3"... the first no other child of `parent` already has.
static func unique_among(parent: Node, wanted: String, node: Node = null) -> String:
	var candidate := wanted
	var n := 1
	while true:
		var other := parent.get_node_or_null(NodePath(candidate))
		if other == null or other == node:
			return candidate
		n += 1
		candidate = "%s %d" % [wanted, n]
	return candidate


## What a thing is called, for people: its own name for itself where it has one (display_name,
## display_name_for_toast), else what it plays or shows (a game's label, the file it holds), else its kind (its
## script's class, else its node class).
static func label_of(node: Node) -> String:
	for m: String in ["display_name", "display_name_for_toast"]:
		if node.has_method(m):
			var s := str(node.call(m)).strip_edges()
			if not s.is_empty():
				return s
	var label: Variant = node.get("game_label")
	if label is String and not (label as String).strip_edges().is_empty():
		return (label as String).strip_edges()
	for prop: String in ["pdf_path", "video_path", "rom_path", "file_path"]:
		var path: Variant = node.get(prop)
		if path is String and not (path as String).is_empty():
			return (path as String).get_file().get_basename()
	var script := node.get_script() as Script
	var kind := script.get_global_name() if script != null else &""
	var raw := String(kind) if kind != &"" else String(node.name)
	if raw.is_empty() or is_made_up(raw):
		raw = node.get_class()
	return raw.to_snake_case().capitalize()
