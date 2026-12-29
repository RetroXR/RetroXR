## SegaActivator -- Sega's Activator for the Genesis: eight panels in a ring on the floor, read by the hand over them.
##
## Each panel's sensor looks up and tells a low limb from a high one: sixteen inputs. Genesis Plus GX (the game's build of
## it) has them as "MD Activator", panel n's low as RetroPad id 2n-2 and its high as 2n-1. A game made for it says so in
## its header (the device letter L). For any other the ring is the three-button pad its own chip makes it: 1 Up, 2 B,
## 3 Right, 4 A, 5 Down, 6 A, 7 Left, 8 C, and START for 4 and 6 together. Panel 1 faces the television; they
## run clockwise.
##
## Hands only, as a headset has no feet: a low punch is a kick. The heights and the reach over a panel are estimated. Held on
## a desktop, a pad's directions and buttons are the panels they stand for, and L or R makes them the high ones.
##
## A model under Model: `Body`, `CordExit`. The adapter and the switch are not asked for.
class_name SegaActivator
extends RetroController

const MODEL := "res://imported-assets/peripherals/console_controllers/genesis_activator.glb"
const CORD := Color8(28, 28, 30)
const PANELS := 8
const TALL := 0.030
## Half across the ring's flats, and how wide its frame is, m.
const HALF := 0.552
const FRAME := 0.092
## How far from the middle a hand is over the frame, and from where to where it breaks a beam, m; from HIGH up it is high.
const NEAR := 0.38
const FAR := 0.75
const LOW := 0.06
const HIGH := 0.95
const TOP := 2.3
const LETTER := "L"
const MD_PAD_3B := 257
## A panel as the button it is on a three-button pad (Genesis Plus GX: Y is A, B is B, A is C).
const AS_PAD := [ControllerBindings.JOYPAD_UP, ControllerBindings.JOYPAD_B, ControllerBindings.JOYPAD_RIGHT, ControllerBindings.JOYPAD_Y,
	ControllerBindings.JOYPAD_DOWN, ControllerBindings.JOYPAD_Y, ControllerBindings.JOYPAD_LEFT, ControllerBindings.JOYPAD_A]
## The button that is each panel, held on a desktop.
const FROM_PAD := [ControllerBindings.JOYPAD_UP, ControllerBindings.JOYPAD_B, ControllerBindings.JOYPAD_RIGHT, ControllerBindings.JOYPAD_Y,
	ControllerBindings.JOYPAD_DOWN, ControllerBindings.JOYPAD_X, ControllerBindings.JOYPAD_LEFT, ControllerBindings.JOYPAD_A]
const UPPER := (1 << ControllerBindings.JOYPAD_L) | (1 << ControllerBindings.JOYPAD_R)

var device_names := PackedStringArray()
## Whether the game in the console reads the sixteen itself.
var reads_panels := false
## What went to the core last, for the suite.
var last_sent := {}

var _hands: Array[Node3D] = []
var _retry := 0
var _rom := ""
var _was := {}          # hand id -> its beam


func _ready() -> void:
	systemid = "genesis"
	device_type = MD_PAD_3B
	_build()
	super._ready()


func label() -> String:
	return "Activator"


func _build() -> void:
	var model := get_node("Model") as Node3D
	if model.get_child_count() == 0:
		model.add_child((load(MODEL) as PackedScene).instantiate())
	model.position = Vector3(0.0, -TALL * 0.5, 0.0)
	var aim := get_node("PointerArea") as Node3D
	var solid := BoxShape3D.new()
	solid.size = Vector3(2.0 * HALF * tan(PI / PANELS), TALL, FRAME)
	for i in PANELS:
		var at := Transform3D(Basis(Vector3.UP, -TAU * i / PANELS), Vector3.ZERO).translated_local(Vector3(0.0, 0.0, FRAME * 0.5 - HALF))
		for parent: Node3D in [self, aim]:
			var shape := parent.get_node("CollisionShape3D") as CollisionShape3D if i == 0 else CollisionShape3D.new()
			shape.shape = solid
			shape.transform = at
			if i > 0:
				parent.add_child(shape)
	(get_node("HandRight") as Node3D).position = Vector3(HALF - FRAME * 0.5, 0.0, 0.0)
	(get_node("HandLeft") as Node3D).position = Vector3(FRAME * 0.5 - HALF, 0.0, 0.0)
	var cord := model.find_child("CordExit", true, false) as Node3D
	if cord != null:
		var out := Transform3D.IDENTITY
		var node := cord
		while node != self:
			out = node.transform * out
			node = node.get_parent() as Node3D
		(get_node("CableAttachPoint") as Node3D).position = out.origin


func _add_cable_to_scene() -> void:
	super._add_cable_to_scene()
	_cable_rope.rope_color = CORD
	if plug_mesh_path.is_empty():
		var shape := C1351Mouse.plug_shape()
		_cable_plug.set_plug_shape(shape["mesh"], shape["exit"])
		_cable_rope.end_anchor_offset = _cable_plug.cable_anchor


# ── The game ──────────────────────────────────────────────────────────────────

## Whether the Genesis game at `path` lists the Activator among its controllers ($190 to $19F of its header).
static func game_reads_it(path: String) -> bool:
	return header_of(path).slice(0x190, 0x1A0).get_string_from_ascii().contains(LETTER)


## A Genesis ROM's first $200 bytes, from a plain dump, a .zip of one or an interleaved .smd; empty when it is not one.
static func header_of(path: String) -> PackedByteArray:
	var raw := PackedByteArray()
	var size := 0
	if path.get_extension().to_lower() == "zip":
		var zip := ZIPReader.new()
		if zip.open(path) != OK:
			return raw
		for entry: String in zip.get_files():
			if entry.get_extension().to_lower() in ["md", "bin", "gen", "smd", "32x"]:
				raw = zip.read_file(entry)
				size = raw.size()
				break
		zip.close()
	else:
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			return raw
		size = f.get_length()
		raw = f.get_buffer(0x200 + 0x4000)
	var out := raw.slice(0, 0x200)
	if size % 1024 == 512 and raw.size() >= 0x200 + 0x4000:
		out = PackedByteArray()
		for i in 0x100:
			out.append(raw[0x200 + 0x2000 + i])
			out.append(raw[0x200 + i])
	return out if out.size() == 0x200 and out.slice(0x100, 0x104).get_string_from_ascii() == "SEGA" else PackedByteArray()


func _follow_game() -> void:
	var rom := _connected_system.rom_path if is_instance_valid(_connected_system) else ""
	if rom == _rom:
		return
	_rom = rom
	set_reads_panels(not rom.is_empty() and game_reads_it(rom))


func set_reads_panels(on: bool) -> void:
	if on == reads_panels:
		return
	reads_panels = on
	device_names = PackedStringArray(["activator"] if on else [])
	print("[SegaActivator] %s" % ("this game reads its panels" if on else "a three-button pad to this game"))
	if is_instance_valid(_cable_plug):
		_cable_plug.device_names = device_names
	if is_instance_valid(_connected_system) and _port_index >= 0:
		_connected_system.reannounce_port(_port_index)


# ── The panels ────────────────────────────────────────────────────────────────

## The beam a point over the ring breaks, 0 to 15 (panel n's low 2n-2, its high 2n-1), or -1. `at` from the ring's middle on
## the floor, its -Z toward the television.
static func beam_at(at: Vector3) -> int:
	var out := Vector2(at.x, at.z).length()
	if out < NEAR or out > FAR or at.y < LOW or at.y > TOP:
		return -1
	return posmod(roundi(atan2(at.x, -at.z) / TAU * PANELS), PANELS) * 2 + int(at.y >= HIGH)


## The hands to ask instead of the rig's, for a suite or a probe.
func set_hands(hands: Array[Node3D]) -> void:
	_hands = hands


## Every beam broken now, as bits.
func _broken() -> int:
	if is_picked_up() or global_basis.y.normalized().y < 0.9:
		_was.clear()
		return 0
	if _hands.is_empty():
		_retry -= 1
		if _retry < 0:
			_retry = 60
			var rig := PadInputShared.find_rig(get_tree())
			for side: String in ["left", "right"]:
				if rig[side] != null:
					_hands.append(rig[side])
	var out := 0
	for hand: Variant in _hands:
		if not is_instance_valid(hand) or (hand is XRController3D and not (hand as XRController3D).get_is_active()):
			continue
		var beam := beam_at(to_local((hand as Node3D).global_position) + Vector3.UP * TALL * 0.5)
		var id: int = (hand as Node3D).get_instance_id()
		if beam >= 0:
			out |= 1 << beam
			if beam != int(_was.get(id, -1)) and hand is XRController3D:
				(hand as XRController3D).trigger_haptic_pulse("haptic", 0.0, 0.3, 0.03, 0.0)
		_was[id] = beam
	return out


## Broken beams as the three-button pad.
static func as_pad(beams: int) -> int:
	var hit: Array[bool] = []
	for i in PANELS:
		hit.append((beams >> (i * 2)) & 3 != 0)
	var out := 0
	for i in PANELS:
		if hit[i]:
			out |= 1 << int(AS_PAD[i])
	# START when both are high, pause when both are low: one button on a pad.
	var both := (beams >> 6) & (beams >> 10) & 3
	if both != 0:
		out = out & ~(1 << ControllerBindings.JOYPAD_Y) | (1 << ControllerBindings.JOYPAD_START)
	return out


## A pad's buttons as the beams they stand for.
static func as_beams(btn: int) -> int:
	var out := 0
	for i in PANELS:
		if (btn >> int(FROM_PAD[i])) & 1:
			out |= 1 << (i * 2 + int(btn & UPPER != 0))
	if (btn >> ControllerBindings.JOYPAD_START) & 1:
		out |= (1 << 7) | (1 << 11)
	return out


func _process(delta: float) -> void:
	_follow_game()
	super._process(delta)


func _send_joypad(btn: int, alx: int, aly: int, _arx: int, _ary: int) -> void:
	btn |= PadInputShared.threshold_to_dpad(Vector2(alx, -aly) / ANALOG_SCALE)
	var beams := _broken()
	btn = beams | as_beams(btn) if reads_panels else as_pad(beams) | btn & ~UPPER
	super._send_joypad(btn, 0, 0, 0, 0)


func _deliver_joypad(pad: Dictionary) -> void:
	last_sent = pad.duplicate()
	super._deliver_joypad(pad)
