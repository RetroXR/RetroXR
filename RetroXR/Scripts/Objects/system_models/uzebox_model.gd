## RetroSystemModelUzebox -- the Uzebox, a bare board on four feet, a stand-in at the outside
## sizes of RetroXR-models uzebox/uzebox/console (docs/dev/uzebox.md).
##
## Its games are files on an SD card, which goes face up into the holder at the back. Two
## Super NES sockets on the front, so that console's pads fit. A picture jack, one sound jack
## and S-Video, and a DC jack. The Uzenet module stands on the EXT header.
class_name RetroSystemModelUzebox
extends RetroSystemModelAnchored

const EXT := "uzebox_ext"
## Where the module's underside's middle is over ExtAnchor.
const EXT_FOOT := Vector3(0.0, 0.0, -0.14)


func _init() -> void:
	name = "UzeboxModel"
	log_tag = "Uzebox"
	body_mm = [Vector3(-50.0, 0.0, -47.8), Vector3(50.0, 15.0, 58.7)]
	port_marks = ["Controller1Anchor", "Controller2Anchor"]
	jack_marks = [[RcaPort.Channel.VIDEO, "VideoAnchor"], [RcaPort.Channel.AUDIO_L, "AudioAnchor"]]
	dc_mark = "PowerAnchor"
	# The card lies face up, its contacts' end in first.
	seat = Transform3D(Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP), Vector3(34.1, 8.95, -31.2))
	insert_way = Vector3.BACK
	power_part = "ButtonPower"
	power_throw = 0.25
	reset_part = "ButtonReset"
	reset_throw = 0.25
	lamp_part = "PowerLED"
	lamp_color = Color(0.2, 1.0, 0.3)
	lamp_energy = 1.6


func _build_case() -> Node3D:
	return UzeboxBody.make(UzeboxBody.CONSOLE)


func svideo_out_jack() -> Dictionary:
	var mouth := part("SVideoAnchor")
	return {} if mouth == null else {"position": place_of(mouth), "normal": Vector3.FORWARD, "drawn": true}


func has_unit_socket(socket_id: String) -> bool:
	return socket_id == EXT


func configure_unit_socket(socket_id: String, socket: Node3D) -> void:
	var zone := socket as XRToolsSnapZone
	var header := part("ExtAnchor")
	if socket_id != EXT or zone == null or header == null:
		super(socket_id, socket)
		return
	var host := socket.get_parent() as Node3D
	zone.transform = host.global_transform.affine_inverse() * global_transform \
		* Transform3D(Basis.IDENTITY, place_of(header) + EXT_FOOT * MM)
	zone.grab_distance = 0.04
	for drawn: String in ["ConnectorPlate", "ConnectorPins"]:
		var plate := zone.get_node_or_null(drawn) as Node3D
		if plate != null:
			plate.visible = false
