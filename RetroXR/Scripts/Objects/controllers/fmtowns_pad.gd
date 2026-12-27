## FmTownsPad -- Fujitsu's FMT-PD102, the control pad that came with the FM TOWNS
## (fujitsu/fmtowns/controller, 130.4 x 19.9 x 69.9 mm).
##
## Geartowns calls it "Original gamepad" and lists it on both ports; on the second a plain joypad is its
## mouse, so the pad gives that name (device_names). It reads A and B as themselves, SELECT as SELECT and
## RUN as START.
##
## The model's frame: Y up from the table, the player toward +Z, the cord out of -Z. A mod's model goes
## in as Model before this is ready, with the GLB's own part names.
class_name FmTownsPad
extends AnimatedController

const MM := 0.001
const CORD := Color8(66, 67, 63)
const CASE := Color8(109, 112, 105)
## [part, bit, press mm].
const BUTTONS := [["ButtonB", ControllerBindings.JOYPAD_B, 1.2], ["ButtonA", ControllerBindings.JOYPAD_A, 1.2],
	["ButtonSelect", ControllerBindings.JOYPAD_SELECT, 0.7], ["ButtonRun", ControllerBindings.JOYPAD_START, 0.7]]


## The core's name for it (RetroSystem.device_names_of).
var device_names := PackedStringArray(["Original gamepad"])


func _ready() -> void:
	_build_shell()
	super._ready()


func _cache_meshes() -> void:
	_anim.buttons.clear()
	for row: Array in BUTTONS:
		var cap := _find_mesh(row[0])
		if cap == null:
			push_warning("[FmTownsPad] control mesh not found: %s" % row[0])
			continue
		_anim.buttons.append({"node": cap, "rest": cap.transform, "bit": row[1], "depth": float(row[2]) * MM, "dir": Vector3.DOWN})
	var disc := find_child("DPadPivot", true, false) as Node3D
	if disc == null:
		push_warning("[FmTownsPad] control not found: DPadPivot")
		return
	_anim.dpad = {"node": disc, "rest": disc.transform, "pivot": disc.position}


func _dpad_tilt_deg() -> float:
	return 4.0


## UP is toward -Z, and goes down.
func _dpad_pitch_sign() -> float:
	return -1.0


func _add_cable_to_scene() -> void:
	super()
	if plug_mesh_path.is_empty() and _cable_plug != null:
		var shape := ConnectorShapes.fmtowns_pad_plug()
		_cable_plug.set_plug_shape(shape["mesh"], shape["exit"])
		_cable_rope.end_anchor_offset = _cable_plug.cable_anchor
	_cable_rope.rope_color = CORD


# ── the stand-in ─────────────────────────────────────────────────────────────

func _build_shell() -> void:
	var model := get_node_or_null("Model") as Node3D
	if model == null or model.get_child_count() > 0:
		return
	var gray := StandInSolids.paint(CASE, 0.55)
	var dark := StandInSolids.paint(Color8(46, 50, 50), 0.45)
	var black := StandInSolids.paint(Color8(19, 21, 25), 0.3)
	var ink := Color8(206, 208, 202)
	# An outline seen from above is (x, z); heights go in negated.
	var flat := Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO)
	var s := StandInSolids.new()
	s.slab(gray, ConnectorShapes.rrect(130.4, 67.0, 14.0, 5, Vector2(0.0, -2.5)), -16.3, -1.2, flat, Vector2(0.97, 0.94))
	s.post(dark, Vector3(-35.2, 16.0, 5.2), Vector3.UP, 0.5, 14.4, -1.0, 28)
	s.slab(dark, ConnectorShapes.rrect(38.0, 20.0, 9.0, 4, Vector2(32.15, 10.1)), -16.5, -15.0, flat)
	s.post(StandInSolids.paint(CORD, 0.6), Vector3(-0.9, 9.8, -34.0), Vector3.FORWARD, 4.9, 4.0, 3.2, 14)
	s.commit(model, "Body")
	StandInSolids.words(model, "FM TOWNS", Vector3(-35.0, 16.45, -22.0), 4.4, ink)
	for row: Array in [["SELECT", 24.05, -16.2], ["RUN", 40.25, -16.2], ["B", 24.05, 23.6], ["A", 40.25, 23.6]]:
		StandInSolids.words(model, row[0], Vector3(row[1], 16.6, row[2]), 2.6, ink)
	var pivot := StandInSolids.empty(model, "DPadPivot", Vector3(-35.2, 17.0, 5.2))
	var disc := StandInSolids.new()
	disc.post(dark, Vector3(0.0, -2.0, 0.0), Vector3.UP, 3.4, 12.1, 11.4, 28)
	for v: Vector3 in [Vector3(9.8, 1.4, 2.6), Vector3(2.6, 1.4, 9.8)]:
		disc.box(black, Vector3(-v.x, 1.2, -v.z), Vector3(v.x, 1.9, v.z))
	disc.commit(pivot, "DPad")
	for row: Array in [["ButtonB", 24.05, 19.9, 10.1, 5.65, black], ["ButtonA", 40.25, 19.9, 10.1, 5.65, black],
			["ButtonSelect", 24.05, 18.1, -9.82, 3.2, dark], ["ButtonRun", 40.25, 18.1, -9.82, 3.2, dark]]:
		var cap := StandInSolids.new()
		cap.post(row[5], Vector3(0.0, -4.5, 0.0), Vector3.UP, 4.5, row[4], float(row[4]) - 0.4, 20)
		cap.commit(StandInSolids.empty(model, str(row[0]) + "Pivot", Vector3(row[1], row[2], row[3])), row[0])
	print("[FmTownsPad] %s built" % name)
