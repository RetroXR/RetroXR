class_name PoseWatch
extends Node3D
## Says when the thing it hangs on has moved, however it was moved and whatever moved it (itself or anything over it), so
## that thing need not be compared with where it stood on every tick. Godot sends the note once a frame at most.

signal moved


## A watch on `node`, calling `heard` for each move.
static func on(node: Node3D, heard: Callable) -> PoseWatch:
	var watch := PoseWatch.new()
	watch.name = "PoseWatch"
	watch.moved.connect(heard)
	node.add_child(watch, false, Node.INTERNAL_MODE_BACK)
	return watch


func _init() -> void:
	set_notify_transform(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		moved.emit()
