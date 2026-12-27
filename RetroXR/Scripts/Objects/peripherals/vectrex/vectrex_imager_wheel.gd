## VectrexImagerWheel -- a color wheel for the 3-D Imager, 90 mm across: half black, half red, green and
## blue, in the sectors of the one that came with 3-D Mine Storm. A primitive stand-in at the size and in
## the frame of RetroXR-models' gce/vectrex/imager-wheel: flat, turning about Z, its title to +Z.
##
## It seats on the Imager's shaft (VectrexImager.WHEEL_SEAT). Pose only; the seat is what a save names.
class_name VectrexImagerWheel
extends XRToolsPickable

const GROUP := "vectrex_imager_wheel"
const SAVE_TYPE := "vectrex_imager_wheel"
## [from, to] degrees counterclockwise from +X, and the color.
const SECTORS := [[0.0, 180.0, "black"], [180.0, 238.0, "blue"], [238.0, 252.0, "red"], [252.0, 360.0, "green"]]


func _ready() -> void:
	super._ready()
	press_to_hold = false
	add_to_group("spawned")
	add_to_group(GROUP)
	var model := get_node_or_null("Model") as Node3D
	if model == null or model.get_child_count() > 0:
		return          # a mod's model is in place
	var built := ConnectorShapes.mesh_of(func(s: ConnectorShapes.Sink) -> void:
		for row: Array in SECTORS:
			var steps := maxi(1, int(ceilf((float(row[1]) - float(row[0])) / 12.0)))
			for i in steps:
				var a := Vector2.from_angle(deg_to_rad(lerpf(row[0], row[1], float(i) / steps))) * 45.0
				var b := Vector2.from_angle(deg_to_rad(lerpf(row[0], row[1], float(i + 1) / steps))) * 45.0
				for z: float in [0.4, -0.4]:
					s.tri(row[2], Vector3(0.0, 0.0, z), Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(0.0, 0.0, signf(z)))
		ConnectorShapes.post(s, "white", Vector2.ZERO, 18.4, 0.0, 0.9, 24)
		ConnectorShapes.post(s, "white", Vector2.ZERO, 18.4, 0.0, -0.9, 24)
		ConnectorShapes.dot(s, "cavity", Vector2.ZERO, 5.0, 0.95, 4),
		{"black": Color8(18, 18, 19), "blue": Color(0.1, 0.22, 0.75), "red": Color(0.75, 0.1, 0.1), "green": Color(0.1, 0.55, 0.2),
			"white": Color8(226, 226, 220)})
	VectrexParts.hang(model, "Wheel", built["mesh"], Transform3D.IDENTITY)
