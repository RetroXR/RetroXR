## RetroSystemModelCdiPortable -- the CD-i players with a screen of their own: the Philips 350 and
## the Sony IVO-V11, in primitives (CdiBody) at the sizes of RetroXR-models' philips/cd-i/console-350
## and sony/cd-i/discman.
##
## Held, one is its own controller, as every handheld is; its pad and its two buttons go in for the
## game. It also has the CD-i's INPUT socket, and a controller plugged in there takes over from it.
## The lid is sprung and lets go when its OPEN control is worked. The display stands up by hand and
## stays where it is left. The Sony's three phono jacks take the game's A/V lead; the 350's are
## 3.5 mm, so its picture goes to a television by the lead every handheld has.
##
## Drawn only: the disc keys, the brightness and color wheels, the LCD, LINE and bass switches, the
## 350's S-VIDEO and RGB sockets.
##
## A mod's model goes in as `shell_path`, a GLB with the same node names.
class_name RetroSystemModelCdiPortable
extends RetroSystemModelHandheld

const MM := 0.001
const EASE := 0.35
const TILT := 0.045
const SCREEN_LIFT := 0.0003
## How far up the Sony's display clears its open disc lid.
const CLEAR_DEG := 75.0

## "power", "eject": [the cap, its throw in mm, the way it goes in]; "lid": how far it opens;
## "display": [how far it stands up, the way it turns]; "face": the way the picture looks, shut;
## "pad": the direction control; "volume": [the wheel, the side its rim shows on, its radius].
const ROWS := {
	"cdi350": {"size": Vector3(190, 56, 289), "power": ["PowerButton", 1.0, Vector3.DOWN], "eject": ["EjectKnob", 1.0, Vector3.LEFT],
		"lid": 50.0, "display": [90.0, 1.0], "face": Vector3.UP, "pad": "Thumbpad", "volume": ["VolumeWheel", 1.0, 14.9]},
	"discman": {"size": Vector3(137, 63, 193), "power": ["PowerSlide", 0.8, Vector3.RIGHT], "eject": ["OpenKey", 1.0, Vector3.DOWN],
		"lid": 50.0, "display": [128.0, -1.0], "face": Vector3.DOWN, "pad": "CursorPad", "volume": ["VolumeWheel", -1.0, 10.0]},
}
## The Sony's phono jacks, in av_port_channels' order.
const JACKS := ["VideoPort", "AudioLeftPort", "AudioRightPort"]

@export var kind := "cdi350"
@export var shell_path := ""

var row: Dictionary = {}

var _case: Node3D = null
var _lid: CdiSwing = null
var _display: CdiSwing = null
var _told_open := false
var _turntable: Node3D = null
var _wheel: Node3D = null
var _wheel_rest := Transform3D.IDENTITY
var _wheel_shown := NAN
var _presses: Array = []       # [cap, rest, joypad bit]
var _pad: Node3D = null
var _pad_rest := Transform3D.IDENTITY


func _ready() -> void:
	row = ROWS.get(kind, {})
	if row.is_empty():
		push_warning("[CDi] no portable called '%s'" % kind)
		return
	_case = RetroSystemModelCdiPlayer.load_shell(shell_path) if not shell_path.is_empty() else CdiBody.raise(kind)
	if _case == null:
		push_warning("[CDi] no case for '%s' (%s)" % [kind, shell_path])
		return
	add_child(_case)
	_glb = _case
	body_size = (row["size"] as Vector3) * MM
	_turntable = part("Turntable")
	_build_screen()
	_bind_keys()
	_build_volume_wheel()
	_hang_lids()
	_setup_screen_light()
	print("[CDi] %s built (%s)" % [kind, shell_path if has_baked_shell() else "primitives"])


func part(part_name: String) -> Node3D:
	return _case.find_child(part_name, true, false) as Node3D if _case != null else null


func place_of(node: Node3D) -> Vector3:
	return to_local(node.global_position)


func prints_own_name() -> bool:
	return true


func brings_own_body() -> bool:
	return true


func card_slot_count() -> int:
	return 0


# --- the picture ------------------------------------------------------------------------

## The game's quad on the panel's face, going where the display goes.
func _build_screen() -> void:
	var lcd := part("Display") as MeshInstance3D
	if lcd == null:
		return
	var face: Vector3 = row["face"]
	var box := lcd.get_aabb()
	var quad := QuadMesh.new()
	quad.size = Vector2(box.size.x, box.size.z)
	screen_size = quad.size
	_screen = MeshInstance3D.new()
	_screen.name = "HandheldScreen"
	_screen.mesh = quad
	_screen_off_material = lcd.get_active_material(0)
	_screen.set_surface_override_material(0, _screen_off_material)
	lcd.get_parent().add_child(_screen)
	var up := Vector3(0.0, 0.0, -face.y)
	var middle := box.get_center() + face * (box.size.y * 0.5 + SCREEN_LIFT)
	_screen.transform = lcd.transform * Transform3D(Basis(Vector3.RIGHT, up, face), middle)
	lcd.visible = false


# --- power, OPEN and the lids -------------------------------------------------------------

func has_start_stop_button() -> bool:
	return true


func has_eject_button() -> bool:
	return true


func configure_buttons(power_btn: VRButton, _reset_btn: VRButton, eject_btn: VRButton) -> void:
	RetroSystemModelCdiPlayer.press_with(self, power_btn, part(str((row["power"] as Array)[0])), row["power"])
	RetroSystemModelCdiPlayer.press_with(self, eject_btn, part(str((row["eject"] as Array)[0])), row["eject"])


func _hang_lids() -> void:
	var cover := part("DiscLidPivot")
	if cover != null:
		# The front lip only: the keys and the pad are on the rest of it.
		var box := CdiSwing.bounds(cover)
		_lid = CdiSwing.hang(self, cover, "DiscLid", float(row["lid"]), -1.0, true,
			AABB(Vector3(box.position.x, box.position.y, box.end.z - 0.018), Vector3(box.size.x, box.size.y, 0.022)))
		_lid.hinge.grip_engages = true
	var leaf := part("DisplayPivot")
	if leaf != null:
		var how: Array = row["display"]
		var face := CdiSwing.bounds(leaf)
		var free := face.end.z if absf(face.end.z) > absf(face.position.z) else face.position.z
		_display = CdiSwing.hang(self, leaf, "Display", float(how[0]), float(how[1]), false,
			AABB(Vector3(face.position.x, face.position.y - 0.002, free - 0.012), Vector3(face.size.x, face.size.y + 0.004, 0.024)))
		_display.hinge.grip_engages = true


func has_spring_latched_lid() -> bool:
	return _lid != null


func play_open() -> void:
	# The Sony's display folds down over the disc lid, so it goes up first.
	if _display_covers_lid() and _display.degrees() < CLEAR_DEG:
		_display.swing_to(_display.open_deg)
	if _lid != null:
		_lid.swing_to(_lid.open_deg)


func _display_covers_lid() -> bool:
	return kind == "discman" and _display != null


func play_close() -> void:
	if _lid != null:
		_lid.swing_to(0.0)


func get_lid_angle_deg() -> float:
	return _lid.degrees() if _lid != null else -1.0


func set_lid_angle_deg(open_deg: float) -> void:
	if _lid != null:
		_lid.swing_to(clampf(open_deg, 0.0, _lid.open_deg), true)


func is_lid_open() -> bool:
	return _lid != null and _lid.is_open()


func get_disc_lid_pivot() -> Node3D:
	return null


## Read each frame, as the PSP's door is: a sprung lid moves without a word.
func _tell_lid() -> void:
	# Folding the Sony's display down pushes the disc lid shut under it.
	if _display_covers_lid() and _lid != null and _lid.is_open() and _display.degrees() < CLEAR_DEG and not _display.is_moving():
		_lid.swing_to(0.0)
	if _lid == null or _lid.is_open() == _told_open:
		return
	_told_open = _lid.is_open()
	var host := get_parent()
	if host != null and host.has_method("lid_reports_open"):
		host.lid_reports_open(_told_open, _lid.hinge)


func configure_cartridge_slot(slot: Node3D) -> void:
	RetroSystemModelCdiPlayer.seat_disc(self, slot, part("DiscSeat"))


func get_cartridge_insert_direction() -> Vector3:
	return -global_transform.basis.y.normalized()


func spin_disc_mechanism(radians: float) -> void:
	if _turntable != null:
		_turntable.rotate_object_local(Vector3.UP, radians)


# --- its own pad ----------------------------------------------------------------------------

func _bind_keys() -> void:
	for pair: Array in [["Button1", ControllerBindings.JOYPAD_B], ["Button2", ControllerBindings.JOYPAD_A]]:
		var cap := part(str(pair[0]))
		if cap != null:
			_presses.append([cap, cap.transform, int(pair[1])])
	_pad = part(str(row["pad"]))
	if _pad != null:
		_pad_rest = _pad.transform


func animate_controls(btn: int, _lstick: Vector2, _rstick: Vector2) -> void:
	for e: Array in _presses:
		var rest: Transform3D = e[1]
		_ease_to(e[0], rest.translated(Vector3(0.0, -MM if (btn >> int(e[2])) & 1 else 0.0, 0.0)))
	if _pad != null:
		var up := float((btn >> ControllerBindings.JOYPAD_UP) & 1) - float((btn >> ControllerBindings.JOYPAD_DOWN) & 1)
		var right := float((btn >> ControllerBindings.JOYPAD_RIGHT) & 1) - float((btn >> ControllerBindings.JOYPAD_LEFT) & 1)
		_ease_to(_pad, Transform3D(Basis(Vector3.RIGHT, -up * TILT) * Basis(Vector3.BACK, -right * TILT) * _pad_rest.basis, _pad_rest.origin))


func _ease_to(node: Node3D, target: Transform3D) -> void:
	node.transform = node.transform.interpolate_with(target, EASE)


func _poke_targets() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Array in _presses:
		out.append({"node": e[0], "rest": e[1], "dir": Vector3.DOWN, "bit": int(e[2])})
	if _pad != null:
		out.append(ControlPoke.rocker(_pad, _pad_rest, _pad_rest.origin, Vector3.DOWN, Vector3.LEFT, Vector3.FORWARD))
	return out


# --- the volume wheel -------------------------------------------------------------------------

func _build_volume_wheel() -> void:
	var how: Array = row["volume"]
	_wheel = part(str(how[0]))
	if _wheel == null:
		return
	_wheel_rest = _wheel.transform
	var pivot := _wheel.get_parent() as Node3D
	var knob := VRKnob.new()
	knob.name = "VolumeSlider"
	knob.deg_at_zero = 135.0
	knob.deg_at_one = -135.0
	knob.engage_radius = 0.02
	knob.rim_drag = true
	knob.rim_travel = 0.03
	knob.haptics = true
	knob.detents = 16
	knob.value = 0.75
	knob.collision_layer = 1 | (1 << 20)
	var turn := Node3D.new()
	turn.name = VRKnob.PIVOT_NAME
	knob.add_child(turn)
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(0.008, 0.014, 0.007)
	col.shape = box
	col.position = Vector3(float(how[1]) * float(how[2]) * MM, 0.0, 0.0)
	knob.add_child(col)
	add_child(knob)
	# A knob turns about its Z; the wheel lies flat, its axle up.
	knob.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), place_of(pivot))
	_volume_knob = knob


func _process(delta: float) -> void:
	super(delta)
	_tell_lid()
	if _wheel != null and _volume_knob != null and _volume_knob.value != _wheel_shown:
		_wheel_shown = _volume_knob.value
		var turned := deg_to_rad(lerpf(_volume_knob.deg_at_zero, _volume_knob.deg_at_one, _wheel_shown))
		_wheel.transform = Transform3D(Basis(Vector3.UP, turned) * _wheel_rest.basis, _wheel_rest.origin)


# --- the sockets ----------------------------------------------------------------------------------

func get_controller_port_count() -> int:
	return 1


func port_count_is_fixed() -> bool:
	return true


func configure_controller_ports(port_zones: Array) -> void:
	var mouth := part("ControllerPort1")
	if mouth != null and not port_zones.is_empty():
		(port_zones[0] as Node3D).transform = Transform3D(RetroSystemModelCdiPlayer.facing(Vector3.RIGHT), place_of(mouth))
	hide_port_placeholders(port_zones)


## The game shuts every socket of a machine that is its own controller; this one has an INPUT.
func configure_handheld_controls(host: Node3D) -> void:
	super(host)
	var socket := host.get_node_or_null("ControllerPort1") as XRToolsSnapZone
	if socket == null:
		return
	socket.visible = true
	socket.enabled = true
	if socket.has_meta(&"cdi_input"):
		return
	socket.set_meta(&"cdi_input", true)
	socket.has_picked_up.connect(func(_what: Node3D) -> void: _own_pad(host, false))
	socket.has_dropped.connect(func() -> void: _own_pad(host, true))


## Its own pad goes quiet while another is plugged in, and has the port back when it is not.
func _own_pad(host: Node3D, on: bool) -> void:
	var own := host.get_node_or_null("HandheldInput")
	if own != null:
		own.set("muted", not on)
	if on and host.has_method("set_controller_port_device"):
		host.call_deferred("set_controller_port_device", 0, 1)


func av_port_channels() -> Array:
	return [RcaPort.Channel.VIDEO, RcaPort.Channel.AUDIO_L, RcaPort.Channel.AUDIO_R] if kind == "discman" else []


func configure_av_ports(ports: Array) -> void:
	for i in mini(ports.size(), JACKS.size()):
		var tip := part(JACKS[i])
		if tip == null:
			continue
		var port := ports[i] as Node3D
		var in_from_tip := (RetroSystemModelCdiPlayer.JACK_BARREL - RetroSystemModelCdiPlayer.PLUG_STANDOFF) * MM
		port.global_transform = global_transform * Transform3D(RetroSystemModelCdiPlayer.facing(Vector3.RIGHT),
			place_of(tip) - Vector3.RIGHT * in_from_tip)
		port.set("show_jack", not has_baked_shell())


func configure_av_legend(legend: AvLegend) -> void:
	if legend != null:
		legend.hide()


func headphone_jack() -> Dictionary:
	var mouth := part("Headphones")
	return {} if mouth == null else {"position": place_of(mouth), "drawn": true,
		"normal": Vector3.LEFT if kind == "discman" else Vector3.RIGHT}


func phones_with_av_ports() -> bool:
	return true


func configure_cable_attach(attach_point: Node3D) -> void:
	var mouth := part("VideoOut")
	if mouth == null:
		mouth = part(JACKS[0])
	if mouth != null:
		attach_point.position = place_of(mouth)
	aim_cable_exit(attach_point, Vector3.RIGHT)
	var drawn := attach_point.get_node_or_null("PortVisual") as MeshInstance3D
	if drawn != null:
		drawn.visible = false


# --- the body ----------------------------------------------------------------------------------------

func configure_handheld_body(host: Node3D) -> void:
	for path in ["CollisionShape3D", "PointerArea/CollisionShape3D"]:
		var col := host.get_node_or_null(path) as CollisionShape3D
		if col != null and col.shape is BoxShape3D:
			col.shape = col.shape.duplicate()
			(col.shape as BoxShape3D).size = Vector3(body_size.x, _solid_height(), body_size.z)
			col.position = Vector3(0.0, _solid_height() * 0.5, 0.0)


## Up to the lid; what stands over it is the display's, which moves.
func _solid_height() -> float:
	return (39.0 if kind == "cdi350" else 36.0) * MM


func get_grip_anchor(is_left: bool) -> Transform3D:
	var x := body_size.x * 0.5
	return Transform3D(Basis(), Vector3(-x if is_left else x, _solid_height() * 0.5, body_size.z * 0.1))
