## Ps4BackButton -- the DualShock 4 Back Button Attachment (CUHYA-0100; sony/ps4/back-button), a primitive:
## two paddles behind the pad that press two of the pad's own buttons. It plugs into the pad's extension
## port and headphone jack (DualShock4's BackButtonSeat).
##
## Which two is its profile's, shown on its round display as one sees it from behind, the pad's grips down:
## the right paddle's button, the profile, the left's. Pressing the display goes on to the next of the three,
## which are those of a unit photographed in all three. The real one assigns any button to either.
##
## The paddles are the pad's to poke (DualShock4 adds poke_targets() to its own), so a press goes out as the
## pad's button does. Its headset socket is drawn only: the core has no headset.
##
## The model's frame: +Y toward the pad, +X the player's right. A mod's model goes in as Model before this is
## ready, with the parts and pivots under the same names.
class_name Ps4BackButton
extends XRToolsPickable

const MM := 0.001
const GROUP := &"ps4_back_button"
## The middle of its two plugs, on the block they stand on, mm: goes to DualShock4.PORTS_AT.
const PORT_SEAT := Vector3(1.575, 32.67, 4.8)
## [left name, left bit, right name, right bit].
const PROFILES := [
	["\u2715", ControllerBindings.JOYPAD_B, "\u25CB", ControllerBindings.JOYPAD_A],
	["\u25A1", ControllerBindings.JOYPAD_Y, "\u25B3", ControllerBindings.JOYPAD_X],
	["L1", ControllerBindings.JOYPAD_L, "R1", ControllerBindings.JOYPAD_R],
]
const DISC_PRESS := 0.0004
const DISC_DIR := Vector3(0.0, 0.975, -0.223)
const PADDLE_DEG := 1.2
const LIT := Color(0.62, 0.84, 1.0)
const HINT_HEIGHT := 0.06

## Which of PROFILES, 0 to 2. Saved.
var profile := 0:
	set(value):
		profile = posmod(value, PROFILES.size())
		_show_profile()

var _pad: DualShock4 = null
var _display: Label3D = null
## {node, rest, side (-1 left, 1 right), entry (its poke target)}.
var _paddles: Array[Dictionary] = []
var _disc: VRButton = null


func _ready() -> void:
	_build()
	super._ready()
	add_to_group("spawned")
	add_to_group(GROUP)
	HeldHint.attach(self, true, HINT_HEIGHT)
	_wire()
	_show_profile()


func _model() -> Node3D:
	return get_node_or_null("Model") as Node3D


## The pad it is on, or null.
func pad() -> DualShock4:
	return _pad if is_instance_valid(_pad) else null


## The pad's word, as it is plugged in and pulled (null).
func seated_on(on_pad: DualShock4) -> void:
	_pad = on_pad
	print("[Ps4BackButton] %s: %s" % [name, "on %s" % on_pad.name if on_pad != null else "off its pad"])


func bit_of(side: float) -> int:
	return int(PROFILES[profile][1 if side < 0.0 else 3])


func next_profile() -> void:
	profile += 1
	print("[Ps4BackButton] %s: profile %d, %s and %s" % [name, profile + 1, PROFILES[profile][0], PROFILES[profile][2]])


## Its paddles as targets of the pad's ControlPoke; the profile changes their bits where they stand.
func poke_targets() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Dictionary in _paddles:
		var part := p["mesh"] as Node3D
		var entry := ControlPoke.button(part, bit_of(p["side"]), Vector3.UP, {"back_button": true, "margin": 0.004})
		p["entry"] = entry
		out.append(entry)
	return out


func _process(delta: float) -> void:
	for p: Dictionary in _paddles:
		var down: bool = pad() != null and not (p.get("entry", {}) as Dictionary).get("_held", {}).is_empty()
		p["now"] = move_toward(float(p["now"]), 1.0 if down else 0.0, delta / 0.05)
		# The free tip comes up toward the pad.
		var turn := Basis(Vector3.BACK, deg_to_rad(PADDLE_DEG * float(p["now"]) * float(p["side"])))
		(p["node"] as Node3D).basis = (p["rest"] as Basis) * turn


func _show_profile() -> void:
	for p: Dictionary in _paddles:
		if p.has("entry"):
			(p["entry"] as Dictionary)["bit"] = bit_of(p["side"])
	if _display != null:
		_display.text = "%s  P%d  %s" % [PROFILES[profile][2], profile + 1, PROFILES[profile][0]]


func _wire() -> void:
	var model := _model()
	if model == null:
		return
	for row: Array in [["PaddleL", -1.0], ["PaddleR", 1.0]]:
		var pivot := model.find_child(str(row[0]) + "Pivot", true, false) as Node3D
		var mesh := model.find_child(row[0], true, false) as MeshInstance3D
		if pivot == null or mesh == null:
			push_warning("[Ps4BackButton] not in the model: %s" % row[0])
			continue
		_paddles.append({"node": pivot, "mesh": mesh, "rest": pivot.basis, "side": row[1], "now": 0.0})
	var disc := model.find_child("Disc", true, false) as MeshInstance3D
	if disc == null:
		push_warning("[Ps4BackButton] not in the model: Disc")
		return
	# The model's own display is a picture of one state; the words over it are the state it is in.
	for i in disc.mesh.get_surface_count():
		var mat := disc.mesh.surface_get_material(i)
		if mat != null and mat.resource_name == "PS4BB_Display":
			var dark := StandardMaterial3D.new()
			dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			dark.albedo_color = Color(0.0, 0.0, 0.0, 0.0)
			disc.set_surface_override_material(i, dark)
	var pivot := model.find_child("DiscPivot", true, false) as Node3D
	var out := -DISC_DIR.normalized()
	# Read from outside with the barrel (+Z) at the bottom.
	var up := (Vector3.FORWARD - out * Vector3.FORWARD.dot(out)).normalized()
	_display = StandInSolids.words(disc, "", Vector3.ZERO, 3.8, LIT, Basis(up.cross(out), up, out))
	_display.name = "Profile"
	var face := _disc_face(disc, disc.transform.affine_inverse().basis * out)
	_display.position = face
	_disc = VRButton.new()
	_disc.name = "Display"
	_disc.state_tint = false
	_disc.trigger_radius = 0.013
	_disc.depress_depth = DISC_PRESS
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.030, 0.005, 0.030)
	col.shape = box
	_disc.add_child(col)
	add_child(_disc)
	_disc.position = model.transform * (pivot.position if pivot != null else disc.position) + out * 0.002
	_disc.set_button_mesh(disc)
	_disc.set_depress_axis_world(global_basis * DISC_DIR)
	_disc.button_pressed.connect(next_profile)


## The middle of the disc's outer face, 0.2 mm out of it, in the disc's frame.
static func _disc_face(disc: MeshInstance3D, out: Vector3) -> Vector3:
	var box := disc.get_aabb()
	var middle := box.get_center()
	var far := -INF
	for i in disc.mesh.get_surface_count():
		for v: Vector3 in disc.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			far = maxf(far, (v - middle).dot(out))
	return middle + out * (far + 0.0002)


# ── the stand-in ─────────────────────────────────────────────────────────────

func _build() -> void:
	var model := _model()
	if model == null or model.get_child_count() > 0:
		return
	var shell := StandInSolids.paint(Color8(24, 24, 26), 0.55)
	var dark := StandInSolids.paint(Color8(12, 12, 13), 0.4)
	var flat := Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO)
	var s := StandInSolids.new()
	s.slab(shell, ConnectorShapes.rrect(96.0, 17.0, 6.0, 4, Vector2(0.0, -10.5)), -18.0, -11.5, flat)
	s.slab(shell, ConnectorShapes.rrect(36.0, 40.0, 9.0, 4), -18.0, -7.0, flat)
	s.slab(shell, ConnectorShapes.rrect(37.0, 14.0, 4.0, 3, Vector2(0.0, 13.8)), -38.9, -16.0, flat)
	s.post(dark, Vector3(0.0, 23.67, 20.0), Vector3.BACK, 0.9, 2.4)
	s.commit(model, "Body")
	var plug := StandInSolids.new()
	var gold := StandInSolids.paint(Color8(198, 166, 92), 0.3, 0.8)
	plug.box(dark, Vector3(-7.0, -3.5, -1.0), Vector3(9.0, 3.5, 1.0))
	plug.box(dark, Vector3(-5.2, -1.5, -9.0), Vector3(1.1, 1.5, 0.0))
	plug.post(gold, Vector3(5.2, 0.0, 0.0), Vector3.FORWARD, 13.0, 1.75, 1.2)
	plug.commit(StandInSolids.empty(model, "ConnectorPivot", Vector3(0.0, 32.67, 5.8)), "Connector")
	for x: float in [-1.0, 1.0]:
		var tag := "PaddleL" if x < 0.0 else "PaddleR"
		var paddle := StandInSolids.new()
		paddle.slab(dark, ConnectorShapes.rrect(42.0, 12.0, 5.0, 4, Vector2(23.0 * x, 0.0)), -1.0, 5.0, flat)
		paddle.commit(StandInSolids.empty(model, tag + "Pivot", Vector3(3.1 * x, 11.61, -11.3)), tag)
	var disc := StandInSolids.new()
	disc.post(dark, Vector3.ZERO, -DISC_DIR, 3.6, 17.6, 17.3, 40)
	disc.commit(StandInSolids.empty(model, "DiscPivot", Vector3(0.0, 7.4, 1.8)), "Disc")
	print("[Ps4BackButton] %s built" % name)
