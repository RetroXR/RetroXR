## UnwiredLinkCable — a link lead of a machine whose core has no link port: the TI-83's, the NC1020's, TI's Graph Link.
##
## A LinkCable in everything but the join: it plugs in, hangs, is saved and travels to the other players. Two cabled
## machines are told nothing, and the log says so once.
##
## A lead with a socket of its own (the Graph Link's box) has it as `LinkPort` under its end B.
class_name UnwiredLinkCable
extends LinkCable

var _told := false


func _ready() -> void:
	super()
	var port := junction_port()
	if port == null:
		return
	# What sits in the box's socket stands inside its shape.
	port.has_picked_up.connect(func(what: Variant) -> void: _exempt(what as PhysicsBody3D))
	port.has_dropped.connect(func() -> void: _exempt(null))


var _guest: PhysicsBody3D = null


func _exempt(body: PhysicsBody3D) -> void:
	var box := get_node("PlugB0") as PhysicsBody3D
	if is_instance_valid(_guest):
		box.remove_collision_exception_with(_guest)
	_guest = body
	if body != null:
		box.add_collision_exception_with(body)


func junction_port() -> LinkPort:
	return get_node_or_null("PlugB0/LinkPort") as LinkPort


func _join(_group: Array[Dictionary]) -> void:
	if not _told:
		_told = true
		print("[UnwiredLinkCable] %s: seated at both ends; this machine's core has no link, so nothing is sent" % name)
