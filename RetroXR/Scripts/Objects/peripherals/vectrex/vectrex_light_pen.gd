## VectrexLightPen -- GCE's Light Pen (1983), a primitive stand-in at the size and in the frame of
## RetroXR-models' gce/vectrex/light-pen: 22.4 across, 145.6 long, the tip toward -Z, the cord out of +Z.
## A thing to hold and to plug into the 2nd player's port; the core does not read it (VectrexLeadGear).
class_name VectrexLightPen
extends VectrexLeadGear

const TIP_AT := Vector3(0.0, 0.0, -0.0246)


func _build_shell() -> void:
	var model := _empty_model()
	if model == null:
		return
	var built := ConnectorShapes.mesh_of(func(s: ConnectorShapes.Sink) -> void:
		ConnectorShapes.post(s, "body", Vector2.ZERO, 11.2, 0.0, 104.2, 18, 10.2)
		ConnectorShapes.post(s, "body", Vector2.ZERO, 11.2, 0.0, -7.7, 18, 5.0)
		ConnectorShapes.post(s, "body", Vector2.ZERO, 4.3, -7.7, -24.6, 14)
		ConnectorShapes.post(s, "cavity", Vector2.ZERO, 1.45, -24.0, -24.7, 10)
		ConnectorShapes.post(s, "rubber", Vector2.ZERO, 5.8, 104.2, 121.0, 14, 4.2)
		ConnectorShapes.box(s, "ink", Vector3(-3.0, 9.0, 20.0), Vector3(3.0, 11.05, 86.0), ["-y"]),
		{"body": Color8(27, 27, 29), "rubber": Color8(20, 20, 21), "ink": Color8(170, 170, 166)})
	VectrexParts.hang(model, "Body", built["mesh"], Transform3D.IDENTITY)
	print("[VectrexLightPen] %s: built, %d triangles" % [name, int(built["tris"])])
