## RoomObjectNames: what enters the room is named after what it is, never "@RigidBody3D@304395".
extends "res://Tests/test_suite.gd"

const NAMES := preload("res://Scripts/Data/room_object_names.gd")
const EXPECTED_CASES := 14


## A node whose script gives it the members a room object can have.
func _scripted(members: String) -> Node3D:
	var gd := GDScript.new()
	gd.source_code = "extends Node3D\n" + members
	gd.reload()
	var n := Node3D.new()
	n.set_script(gd)
	return n


func _ready() -> void:
	suite_tag = "room_names"
	get_tree().create_timer(20.0).timeout.connect(func() -> void:
		push_error("[room_names] TIMEOUT")
		get_tree().quit(1))

	_ok(NAMES.is_made_up("@RigidBody3D@304395"), "names/a node nobody named is recognised")
	_ok(not NAMES.is_made_up("TwoXlTiger"), "names/a real name is not")

	var own := _scripted("func display_name() -> String:\n\treturn \"BS-X (English)\"\n")
	_eq(NAMES.label_of(own), "BS-X (English)", "names/a thing's own name for itself comes first")
	var game := _scripted("var game_label := \"Chrono Trigger\"\nvar rom_path := \"/r/ct.sfc\"\n")
	_eq(NAMES.label_of(game), "Chrono Trigger", "names/then the game it plays")
	var file := _scripted("var rom_path := \"/roms/Super Mario World (USA).sfc\"\n")
	_eq(NAMES.label_of(file), "Super Mario World (USA)", "names/then the file it holds")
	var bare := RigidBody3D.new()
	_ok(not NAMES.label_of(bare).begins_with("@") and not NAMES.label_of(bare).is_empty(), "names/at worst its kind, never a made-up name",
		NAMES.label_of(bare))

	# The room is this suite's scene: a thing added to it is named a frame later; a part inside it is left alone.
	var a := _scripted("func display_name() -> String:\n\treturn \"Super Famicom\"\n")
	var b := _scripted("func display_name() -> String:\n\treturn \"Super Famicom\"\n")
	var fixture := _scripted("func display_name() -> String:\n\treturn \"Lamp\"\n")
	fixture.name = "DeskLamp"
	var part := _scripted("func display_name() -> String:\n\treturn \"Pad\"\n")
	NAMES.watch(get_tree())
	NAMES.watch(get_tree())
	_ok(get_tree().node_added.is_connected(NAMES._on_node_added), "names/watching the tree, once")
	add_child(a)
	add_child(b)
	add_child(fixture)
	a.add_child(part)
	_ok(NAMES.is_made_up(String(a.name)), "names/not before the thing is ready and set up")
	await get_tree().process_frame
	_eq(String(a.name), "Super Famicom", "names/a thing in the room is named after what it is")
	_eq(String(b.name), "Super Famicom 2", "names/the second of the same is numbered")
	_eq(String(fixture.name), "DeskLamp", "names/a thing that has a name keeps it")
	_ok(NAMES.is_made_up(String(part.name)), "names/a part inside a thing is not the room's to name")
	_eq(NAMES.unique_among(self, "Super Famicom", a), "Super Famicom", "names/a thing does not clash with itself")
	var odd := _scripted("func display_name() -> String:\n\treturn \"a/b:c\"\n")
	add_child(odd)
	await get_tree().process_frame
	_eq(String(odd.name), "a_b_c", "names/characters a node name cannot hold are replaced")

	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()
