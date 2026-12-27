## What the Vectrex's stand-ins share: hanging a built mesh on a parent. Names no other class of the
## game's, so the plain things a room is saved with (the overlay, the color wheel) load without the
## controllers.
class_name VectrexParts
extends Object


static func hang(parent: Node3D, part: String, mesh: Mesh, at: Transform3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part
	mi.mesh = mesh
	parent.add_child(mi)
	mi.transform = at
	return mi
