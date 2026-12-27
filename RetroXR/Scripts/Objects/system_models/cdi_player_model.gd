## RetroSystemModelCdiPlayer -- the CD-i players that sit under a television: the Philips 910, 210,
## 220 (both generations), 450, 550, 470, 490, 605 and 660, in primitives (CdiBody) at the sizes of
## RetroXR-models' philips/cd-i. `kind` says which; ROWS has what differs, and CdiParts where every
## socket and moving part is.
##
##   the disc     a motor tray (a flap opens for it on the 220s, a slide follows it out on the 605
##                and the 660) or, on the 450 and the 550, a lid lifted by hand;
##   the ports    the eight-pin INPUT sockets, front and back; the phono jacks; S-VIDEO, SCART, RF
##                and PHONES where the player has them; its own mains inlet;
##   the bay      behind the plate on the 210's, the 220's and the 470's back, and under the 450's
##                cover: the Digital Video Cartridge (the "philips_dvc" unit).
##
## ON/OFF is POWER and OPEN the tray's button. PLAY, STOP, PREVIOUS, NEXT, PAUSE, the headphone
## volume knob and the 605's floppy drive are drawn only: the game has nothing for them to do.
##
## A mod's model goes in as `shell_path`, a GLB with the same node names; everything else stays.
class_name RetroSystemModelCdiPlayer
extends RetroSystemModel

const MM := 0.001
const DISC_HALF := 0.0006
const TRAY_TIME := 1.3
const FLAP_TIME := 0.4
## A phono jack's barrel stands this far out of its panel, and a seated plug's origin this far.
const JACK_BARREL := 8.0
const PLUG_STANDOFF := 10.02
const COAX_PORT := "res://Scenes/Objects/cables/coax_port.tscn"
const RCA_JACK := "res://Scenes/Objects/cables/rca_jack.tscn"
const DVC_SOCKET := "cdi_dvc"
const JACKS := ["VideoOut", "AudioOutL", "AudioOutR"]

## "size": the case, mm; "power", "open": [the cap, its throw, the way it goes in]; "latch": POWER
## stays in while on; "travel": the tray's; "slide": [how far the second slide goes, how far it
## rises], once the tray is SLIDE_FROM out; "channel": the RF switch [way, throw, the channel at
## rest, the other]; "roll": the inlet's turn; "bay": the cartridge's place [underside middle, yaw];
## "plate": the bay's cover [its middle, its size, the way out].
const SLIDE_FROM := 100.0
const ROWS := {
	"cdi910": {"size": Vector3(420, 93, 400), "power": ["ButtonPower", 1.5], "open": ["ButtonOpenClose", 1.0], "travel": 155.0,
		"channel": [Vector3.LEFT, 3.0, 4, 3], "inlet": "c18"},
	"cdi210": {"size": Vector3(420, 90, 290), "power": ["ButtonPower", 1.0], "open": ["ButtonOpen", 1.0], "travel": 152.0,
		"inlet": "c8p", "bay": [Vector3(29, 27, -86), 180.0], "plate": [Vector3(29, 52.05, -141.2), Vector3(150, 2.6, 54.3)]},
	"cdi220": {"size": Vector3(420, 90, 290), "power": ["ButtonPower", 1.0], "open": ["ButtonOpen", 1.0], "travel": 146.0,
		"channel": [Vector3.DOWN, 2.6, 3, 4], "inlet": "c8p", "bay": [Vector3(29, 27, -86), 180.0],
		"plate": [Vector3(29, 52.05, -141.2), Vector3(150, 2.6, 54.3)]},
	"cdi220mk1": {"size": Vector3(420, 90, 400), "power": ["ButtonPower", 1.0], "open": ["ButtonOpen", 1.0], "travel": 146.0,
		"inlet": "c18", "roll": -90.0},
	"cdi450": {"size": Vector3(299, 58, 186), "power": ["PowerButton", 1.5, Vector3.LEFT], "lid": 69.0,
		"bay": [Vector3(-73.9, 29.5, 0), 90.0], "plate": [Vector3(-73.4, 58.25, 0), Vector3(107.6, 17.5, 146.8), Vector3.UP]},
	"cdi470": {"size": Vector3(260, 85, 290), "power": ["ButtonPower", 3.2], "latch": true, "open": ["ButtonOpen", 0.8], "travel": 150.0,
		"inlet": "c8", "bay": [Vector3(63, 33, -88), 180.0], "plate": [Vector3(62.55, 53.75, -143.9), Vector3(122.2, 2.6, 44.2)]},
	"cdi605": {"size": Vector3(420, 99, 378), "power": ["ButtonPower", 1.5], "open": ["ButtonOpen", 0.9], "travel": 168.0,
		"slide": [68.3, 6.2], "inlet": "c14", "roll": -90.0},
	"cdi660": {"size": Vector3(435, 105, 282), "power": ["ButtonPower", 1.5], "open": ["ButtonOpen", 1.0], "travel": 156.0,
		"slide": [56.3, 6.2], "inlet": "c14"},
}

## The player this is: a case of CdiBody's.
@export var kind := "cdi910"
## A mod's model instead of the primitives.
@export var shell_path := ""

var row: Dictionary = {}

var _case: Node3D = null
var _tray: Node3D = null
var _tray_rest := Vector3.ZERO
var _tray_out := 0.0
var _tray_tween: Tween = null
var _flap: Node3D = null
var _slide: Node3D = null
var _slide_rest := Vector3.ZERO
var _lid: CdiSwing = null
var _told_open := false
var _door: CdiSwing = null
var _front_port: XRToolsSnapZone = null
var _turntable: Node3D = null
var _power_btn: VRButton = null
var _ch_slider: VRSlider = null
var _rf_channel := 0


func _init() -> void:
	name = "CdiPlayer"


func _ready() -> void:
	row = ROWS.get(CdiBody.case_of(kind), {})
	if row.is_empty():
		push_warning("[CDi] no player called '%s'" % kind)
		return
	_case = _make_case()
	if _case == null:
		push_warning("[CDi] no case for '%s' (%s)" % [kind, shell_path])
		return
	add_child(_case)
	_mark_inlet()
	_turntable = part("Turntable")
	_bind_tray()
	_bind_lid()
	_bind_door()
	_dress_jacks()
	_build_channel_switch()
	_bind_light()
	print("[CDi] %s built (%s)" % [kind, shell_path if has_baked_shell() else "primitives"])


func _make_case() -> Node3D:
	return load_shell(shell_path) if not shell_path.is_empty() else CdiBody.raise(kind)


## A mod's model, under the name that says it is one.
static func load_shell(path: String) -> Node3D:
	var scene := load(path) as PackedScene
	var out := scene.instantiate() as Node3D if scene != null else null
	if out != null:
		out.name = "Shell"
	return out


func part(part_name: String) -> Node3D:
	return _case.find_child(part_name, true, false) as Node3D if _case != null else null


## Where a part or an empty is, in this model's frame.
func place_of(node: Node3D) -> Vector3:
	return to_local(node.global_position)


## A socket's turn for a plug that arrives along -`out`: a plug goes into a socket along its -Z and
## is rolled half round about it.
static func facing(out: Vector3) -> Basis:
	return Basis(Vector3.UP, atan2(out.x, out.z)) * Basis(Vector3.BACK, PI)


func prints_own_name() -> bool:
	return true


func brings_own_body() -> bool:
	return true


func card_slot_count() -> int:
	return 0


# --- power ----------------------------------------------------------------------------

## The primitives' inlet is the game's own, stood in the back's cutout (power_inlet_transform); a
## model's is its own, which the game finds by name -- but the game stands every inlet upright, so
## one mounted on end is placed from here too.
func _mark_inlet() -> void:
	var mouth := part("ACInPort")
	if mouth != null and _roll() != 0.0:
		mouth.name = "MainsInlet"


func _roll() -> float:
	return deg_to_rad(float(row.get("roll", 0.0)))


## In the machine's frame, +Z out of the back.
func power_inlet_transform() -> Transform3D:
	var mouth := part("MainsInlet")
	if mouth == null:
		return Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.03, -float((row["size"] as Vector3).z) * 0.5 * MM))
	var port := get_parent().get_node_or_null(SystemPower.INLET_NAME) as Node3D if get_parent() != null else null
	var drawn := port.get_node_or_null("Inlet") as MeshInstance3D if port != null else null
	var depth := (drawn.transform * drawn.get_aabb()).end.z if drawn != null and drawn.mesh != null else 0.0
	if drawn != null and has_baked_shell():
		drawn.visible = false
	return transform * Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.BACK, _roll()), place_of(mouth) + Vector3(0.0, 0.0, depth))


func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	if reset_btn != null:
		reset_btn.set_active(false)
	_power_btn = power_btn
	press_with(self, power_btn, part(str((row["power"] as Array)[0])), row["power"])
	if row.has("open"):
		press_with(self, eject_btn, part(str((row["open"] as Array)[0])), row["open"])


## One of the machine's buttons on a cap of the case: `how` is [cap, throw in mm, the way in].
static func press_with(model: Node3D, btn: VRButton, cap: Node3D, how: Array) -> void:
	var mesh := cap as MeshInstance3D
	if btn == null or mesh == null:
		return
	btn.depress_depth = float(how[1]) * MM
	btn.set_latched_pressed(false)
	btn.set_button_mesh(mesh)
	btn.global_position = mesh.global_transform * mesh.get_aabb().get_center()
	var way: Vector3 = how[2] if how.size() > 2 else Vector3.FORWARD
	btn.set_depress_axis_world((model.global_basis * way).normalized())
	var lbl := btn.get_node_or_null("ButtonLabel") as Label3D
	if lbl != null:
		lbl.hide()


func _bind_light() -> void:
	_power_light_mesh = part("PowerLight") as MeshInstance3D
	if _power_light_mesh != null:
		prep_power_light(Color(0.35, 1.0, 0.45), Color(0.35, 1.0, 0.45), 0.00003, 1.6)
		set_power_light(false)


func on_power_on() -> void:
	super()
	if bool(row.get("latch", false)) and _power_btn != null:
		_power_btn.set_latched_pressed(true)
	set_power_light(true)


func on_power_off() -> void:
	super()
	if bool(row.get("latch", false)) and _power_btn != null:
		_power_btn.set_latched_pressed(false)
	set_power_light(false)


# --- the disc -------------------------------------------------------------------------

func has_eject_button() -> bool:
	return row.has("open")


func _bind_tray() -> void:
	if not row.has("travel"):
		return
	# The 910's seat stands on the case; every other's rides the pivot the tray hangs from.
	var tray := part("DiscTray")
	_tray = tray if kind == "cdi910" or tray == null else tray.get_parent() as Node3D
	if _tray != null:
		_tray_rest = _tray.position
	_flap = part("FlapPivot")
	_slide = part("DiscTraySlidePivot")
	if _slide != null:
		_slide_rest = _slide.position


## The tray at rest carries the disc out with it; under a lid the disc stays where it is.
func get_disc_lid_pivot() -> Node3D:
	return _tray


func play_open() -> void:
	if _lid != null:
		if not _lid.is_open():
			_lid.swing_to(_lid.open_deg)
			_told_open = true
		return
	_run_tray(1.0)


func play_close() -> void:
	if _lid != null:
		if _lid.is_open():
			_lid.swing_to(0.0)
		_told_open = false
		return
	_run_tray(0.0)


## The whole ride, 0 shut to 1 out: the flap's part of it first, then the tray's.
func _run_tray(to: float) -> void:
	if _tray == null:
		return
	if _tray_tween != null and _tray_tween.is_valid():
		_tray_tween.kill()
	_tray_tween = create_tween()
	_tray_tween.tween_method(_pose_tray, _tray_out, to, TRAY_TIME + (FLAP_TIME if _flap != null else 0.0))


func _pose_tray(at: float) -> void:
	_tray_out = at
	var lead := FLAP_TIME / (TRAY_TIME + FLAP_TIME) if _flap != null else 0.0
	if _flap != null:
		_flap.rotation.x = PI * 0.5 * smoothstep(0.0, lead, at)
	var out := float(row["travel"]) * (0.5 - 0.5 * cos(PI * clampf((at - lead) / (1.0 - lead), 0.0, 1.0)))
	_tray.position = _tray_rest + Vector3(0.0, 0.0, out * MM)
	if _slide != null:
		var along := clampf((out - SLIDE_FROM) / (float(row["travel"]) - SLIDE_FROM), 0.0, 1.0)
		_slide.position = _slide_rest + Vector3(0.0, float(row["slide"][1]) * minf(1.0, along * 3.0), float(row["slide"][0]) * along) * MM


func is_tray_moving() -> bool:
	if _lid != null:
		return _lid.is_moving()
	return _tray_tween != null and _tray_tween.is_valid() and _tray_tween.is_running()


func configure_cartridge_slot(slot: Node3D) -> void:
	seat_disc(self, slot, part("DiscSeat"))


## The slot on the seat's empty, which marks a seated disc's underside.
static func seat_disc(model: Node3D, slot: Node3D, seat: Node3D) -> void:
	if seat != null:
		slot.global_transform = Transform3D(model.global_basis, seat.global_position + model.global_basis.y.normalized() * DISC_HALF)
	var visual := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if visual != null:
		visual.hide()


func get_cartridge_insert_direction() -> Vector3:
	return -global_transform.basis.y.normalized()


func spin_disc_mechanism(radians: float) -> void:
	if _turntable != null:
		_turntable.rotate_object_local(Vector3.UP, radians)


# --- the lid (the 450, the 550) ---------------------------------------------------------

func _bind_lid() -> void:
	var cover := part("DiscCoverPivot")
	if not row.has("lid") or cover == null:
		return
	var box := CdiSwing.bounds(cover)
	_lid = CdiSwing.hang(self, cover, "DiscLid", float(row["lid"]), -1.0, false,
		AABB(Vector3(box.position.x, box.position.y, box.get_center().z), Vector3(box.size.x, box.size.y + 0.006, box.size.z * 0.5 + 0.004)))
	_lid.hinge.grip_engages = true
	_lid.swung.connect(_on_lid_swung)


## A hand moved it: the machine is told as it passes from shut to open and back.
func _on_lid_swung(_deg: float) -> void:
	if _lid.is_open() == _told_open:
		return
	_told_open = _lid.is_open()
	var host := get_parent()
	if host != null and host.has_method("lid_reports_open"):
		host.lid_reports_open(_told_open, _lid.hinge)


func has_spring_latched_lid() -> bool:
	return _lid != null


func get_lid_angle_deg() -> float:
	return _lid.degrees() if _lid != null else -1.0


func set_lid_angle_deg(open_deg: float) -> void:
	if _lid != null:
		_lid.swing_to(clampf(open_deg, 0.0, _lid.open_deg), true)
		_told_open = _lid.is_open()


func is_lid_open() -> bool:
	return _lid != null and _lid.is_open()


# --- the door over the 220's front sockets ------------------------------------------------

func _bind_door() -> void:
	var leaf := part("PortDoorPivot")
	if leaf == null:
		return
	var box := CdiSwing.bounds(leaf)
	_door = CdiSwing.hang(self, leaf, "PortDoor", 88.0, 1.0, false, box.grow(0.004))
	_door.hinge.grip_engages = true
	_door.swung.connect(func(_deg: float) -> void: _hold_door())


## A lead in one of its sockets holds the door down.
func _hold_door() -> void:
	if _door == null:
		return
	var phones := get_parent().get_node_or_null("PhonesOut") as XRToolsSnapZone if get_parent() != null else null
	for socket: XRToolsSnapZone in [_front_port, phones]:
		if is_instance_valid(socket) and socket.has_snapped_object() and _door.degrees() < _door.open_deg:
			_door.swing_to(_door.open_deg)
			return


# --- the sockets --------------------------------------------------------------------------

func get_controller_port_count() -> int:
	return 2 if part("ControllerPort2") != null else 1


func port_count_is_fixed() -> bool:
	return true


func configure_controller_ports(port_zones: Array) -> void:
	for i in port_zones.size():
		var mouth := part("ControllerPort%d" % (i + 1))
		if mouth == null:
			continue
		var at := place_of(mouth)
		(port_zones[i] as Node3D).transform = Transform3D(facing(Vector3.BACK if at.z > 0.0 else Vector3.FORWARD), at)
	hide_port_placeholders(port_zones)
	if _door != null and not port_zones.is_empty():
		_front_port = port_zones[0] as XRToolsSnapZone
		if _front_port != null:
			_front_port.has_picked_up.connect(func(_what: Node3D) -> void: _hold_door())


func av_port_channels() -> Array:
	return [RcaPort.Channel.VIDEO, RcaPort.Channel.AUDIO_L, RcaPort.Channel.AUDIO_R]


## Whether the game's own phono jacks are drawn: on the primitives, and on the 910's model, which
## has always worn them.
func _games_jacks() -> bool:
	return not has_baked_shell() or kind == "cdi910"


func configure_av_ports(ports: Array) -> void:
	for i in mini(ports.size(), JACKS.size()):
		var tip := part(JACKS[i])
		if tip == null:
			continue
		var port := ports[i] as Node3D
		port.global_transform = global_transform * Transform3D(facing(Vector3.FORWARD),
			place_of(tip) + Vector3(0.0, 0.0, JACK_BARREL - PLUG_STANDOFF) * MM)
		port.set("show_jack", _games_jacks())
	_build_rf_out()


func configure_av_legend(legend: AvLegend) -> void:
	if legend != null:
		legend.hide()


## The 910's model with the game's phono jacks: its own hidden, and REMOTE IN, which the game has
## nothing for, drawn with the game's.
func _dress_jacks() -> void:
	var drawn := part("PhonoJacks")
	var mouth := part("RemoteIn")
	if not has_baked_shell() or not _games_jacks() or drawn == null or mouth == null:
		return
	drawn.visible = false
	var jack := (load(RCA_JACK) as PackedScene).instantiate() as Node3D
	jack.name = "RemoteInJack"
	jack.set("jack_color", Color(0.93, 0.45, 0.08))
	add_child(jack)
	jack.transform = Transform3D(facing(Vector3.FORWARD), place_of(mouth) + Vector3(0.0, 0.0, JACK_BARREL * MM))


## RF OUT where it is an F socket: a coax lead to a set's aerial input, on the switch's channel.
## The 210's is the round European plug, which no lead in the room fits; it is drawn only.
func _build_rf_out() -> void:
	var mouth := part("RFOut")
	if mouth == null or not row.has("channel") or get_node_or_null("RfOut") != null:
		return
	var port := (load(COAX_PORT) as PackedScene).instantiate() as Node3D
	port.name = "RfOut"
	port.set("direction", RcaPort.Direction.OUT)
	port.set("rf_feed", true)
	var drawn := port.get_node_or_null("CoaxJack") as Node3D
	if drawn != null:
		drawn.visible = false
	add_child(port)
	port.transform = Transform3D(Basis(Vector3.UP, PI), place_of(mouth))


func _back_seat(mark_name: String) -> Dictionary:
	var mouth := part(mark_name)
	return {} if mouth == null else {"position": place_of(mouth), "normal": Vector3.FORWARD, "up": Vector3.UP}


func svideo_out_jack() -> Dictionary:
	var seat := _back_seat("SVideoOut")
	return seat if not seat.is_empty() else _back_seat("YCOut")


func scart_out_jack() -> Dictionary:
	var seat := _back_seat("ScartOut")
	return seat if not seat.is_empty() else _back_seat("ScartPort")


## PHONES on the front. All but the 220's are the big 6.3 mm jack; the game's headphones go in as
## they do with an adaptor.
func headphone_jack() -> Dictionary:
	for mark_name: String in ["PhonesJack", "HeadphoneJack"]:
		var mouth := part(mark_name)
		if mouth != null:
			return {"position": place_of(mouth), "normal": Vector3.BACK}
	return {}


func phones_with_av_ports() -> bool:
	return not headphone_jack().is_empty()


func configure_cable_attach(attach_point: Node3D) -> void:
	var rear := part(JACKS[0])
	if rear != null:
		attach_point.global_position = rear.global_position
	attach_point.rotation = Vector3.ZERO


# --- the RF channel switch ----------------------------------------------------------------

func _build_channel_switch() -> void:
	var pivot := part("ChannelSwitchPivot")
	var knob := part("ChannelSwitch") as MeshInstance3D
	if not row.has("channel") or pivot == null or knob == null:
		return
	var how: Array = row["channel"]
	_rf_channel = int(how[2])
	var way: Vector3 = how[0]
	var throw := float(how[1]) * MM
	var slider := VRSlider.new()
	slider.name = "ChannelSlide"
	slider.axis_local = way
	slider.travel = throw
	slider.steps = 2
	slider.value = 0.0
	slider.collision_layer = 1 | (1 << 20)
	slider.engage_radius = 0.020
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.008, 0.008, 0.008) + way.abs() * throw
	col.shape = box
	col.position = Vector3(0.0, 0.0, -0.003)
	slider.add_child(col)
	add_child(slider)
	slider.position = place_of(pivot) + way * throw * 0.5
	slider.set_knob_mesh(knob)
	slider.value_changed.connect(_on_channel_slid)
	_ch_slider = slider


func _on_channel_slid(value: float) -> void:
	var how: Array = row["channel"]
	var next := int(how[2] if value < 0.5 else how[3])
	if next == _rf_channel:
		return
	_rf_channel = next
	print("[CDi] channel switch -> %d" % next)
	var host := get_parent()
	if host != null and host.has_method("on_rf_channel_changed"):
		host.call("on_rf_channel_changed")


func get_rf_channel() -> int:
	return _rf_channel


func rf_channel_options() -> Array:
	return [int(row["channel"][2]), int(row["channel"][3])] if row.has("channel") else []


func set_rf_channel(channel: int) -> void:
	if _ch_slider != null and rf_channel_options().has(channel):
		_ch_slider.set_value(0.0 if channel == int(row["channel"][2]) else 1.0)


# --- the Digital Video Cartridge's bay ------------------------------------------------------

## The 550 left the shop with its cartridge in and the 490 has no bay.
func has_unit_socket(socket_id: String) -> bool:
	return socket_id == DVC_SOCKET and row.has("bay") and not CdiBody.SAME_CASE.has(kind)


## The cartridge lies flat, its printed end out of the back (or, in the 450, to the middle of the
## case). The plate over the bay comes off to put it in and goes back on over it.
func configure_unit_socket(socket_id: String, socket: Node3D) -> void:
	var zone := socket as XRToolsSnapZone
	if zone == null or socket_id != DVC_SOCKET:
		return
	var bay: Array = row["bay"]
	var seat := transform * Transform3D(Basis(Vector3.UP, deg_to_rad(float(bay[1]))), (bay[0] as Vector3) * MM)
	zone.transform = seat
	zone.grab_distance = 0.10
	for drawn: String in ["ConnectorPlate", "ConnectorPins"]:
		var n := zone.get_node_or_null(drawn) as Node3D
		if n != null:
			n.visible = false
	zone.has_picked_up.connect(func(_what: Node3D) -> void: _guard(false))
	zone.has_dropped.connect(func() -> void: _guard(true))
	var plate: Array = row["plate"]
	var up: Vector3 = plate[2] if plate.size() > 2 else Vector3.FORWARD
	var turn := Basis.IDENTITY if up == Vector3.UP else Basis(Vector3.RIGHT, -PI * 0.5)
	var slot := build_port_cover_slot(socket_id, zone, Transform3D(turn, (plate[0] as Vector3) * MM), (plate[1] as Vector3) * MM)
	slot.has_picked_up.connect(_wear_plate)


## The 450's plug guard, in the bay until a cartridge is.
func _guard(there: bool) -> void:
	var guard := part("ConnectorGuard")
	if guard != null:
		guard.visible = there


## The case's own plate, on the cover that comes off.
func _wear_plate(what: Node3D) -> void:
	var cover := what as PortCover
	var own := part("CartridgeCover" if row.has("lid") else "DvcCover") as MeshInstance3D
	if own != null:
		own.visible = false
	if cover == null or own == null or cover.has_node("Shell"):
		return
	var shell := Node3D.new()
	shell.name = "Shell"
	var copy := own.duplicate() as MeshInstance3D
	copy.visible = true
	shell.add_child(copy)
	cover.add_child(shell)
	var plate: Array = row["plate"]
	var up: Vector3 = plate[2] if plate.size() > 2 else Vector3.FORWARD
	var turn := Basis.IDENTITY if up == Vector3.UP else Basis(Vector3.RIGHT, -PI * 0.5)
	copy.transform = Transform3D(turn, (plate[0] as Vector3) * MM).affine_inverse() * (global_transform.affine_inverse() * own.global_transform)
	var plain := cover.get_node_or_null("Mesh") as Node3D
	if plain != null:
		plain.visible = false


# --- placement ------------------------------------------------------------------------------

## The case only: a tray that slid out as a solid would shove what stands before the player.
func configure_collision(host: Node3D) -> void:
	var size := (row["size"] as Vector3) * MM
	for path in ["CollisionShape3D", "PointerArea/CollisionShape3D"]:
		var col := host.get_node_or_null(path) as CollisionShape3D
		if col != null and col.shape is BoxShape3D:
			col.shape = col.shape.duplicate()
			(col.shape as BoxShape3D).size = size
			col.position = Vector3(0.0, size.y * 0.5, 0.0)
