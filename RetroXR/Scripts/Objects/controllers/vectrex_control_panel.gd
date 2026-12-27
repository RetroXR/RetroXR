## VectrexControlPanel -- the Vectrex's control panel, a primitive stand-in at the size and in the
## frame of RetroXR-models' gce/vectrex/controller (196.8 x 58.8 x 72.7 mm): Y up from the table, the
## player toward +Z, the cord up out of its back.
##
## An analog stick on the left and four buttons in a row, 1 to 4 from the left, which the core reads as
## A, B, X and Y. The core gives its D-pad bits full deflection and lets them override the stick, so
## this never sends them: a D-pad's press goes out as a full push of the stick instead.
##
## It folds into the console's bay by HingePoint (RetroSystemModelVectrex.PAD_ZONE), which is only how
## it is put away: the cord stays in its port.
class_name VectrexControlPanel
extends AnimatedController

const MM := 0.001
const TILT := 9.06
const PRESS := 0.001
const STICK_AT := Vector3(-50.7, 27.725, -35.6458)
const BUTTON_X := [-6.4, 18.9, 44.2, 69.5]
const BUTTON_Y := 37.762
const BUTTON_Z := -34.4504
const BUTTONS := [ControllerBindings.JOYPAD_A, ControllerBindings.JOYPAD_B, ControllerBindings.JOYPAD_X, ControllerBindings.JOYPAD_Y]
const DPAD := (1 << ControllerBindings.JOYPAD_UP) | (1 << ControllerBindings.JOYPAD_DOWN) \
	| (1 << ControllerBindings.JOYPAD_LEFT) | (1 << ControllerBindings.JOYPAD_RIGHT)
## Under this the left stick is at rest and the right one is asked.
const DEAD := 3000

const CASE := Color8(40, 40, 41)
const GLOSS := Color8(18, 18, 19)
const KNOB := Color8(186, 186, 182)
const INK := Color8(214, 214, 208)
const CORD := Color8(26, 26, 28)

static var _plug: Dictionary = {}

## The last frame it sent (the tests read it).
var last_sent: Dictionary = {}


func _ready() -> void:
	add_to_group(RetroSystemModelVectrex.PAD_GROUP)
	_build_shell()
	super._ready()


func _cache_meshes() -> void:
	_anim.buttons.clear()
	var normal := Vector3(0.0, cos(deg_to_rad(TILT)), sin(deg_to_rad(TILT)))
	for i in 4:
		var cap := _find_mesh("Button%d" % (i + 1))
		if cap == null:
			push_warning("[VectrexControlPanel] control mesh not found: Button%d" % (i + 1))
			continue
		_anim.buttons.append({"node": cap, "rest": cap.transform, "bit": BUTTONS[i], "depth": PRESS,
			"dir": cap.get_parent_node_3d().global_basis.inverse() * (global_basis * -normal)})
	var stick := find_child("StickPivot", true, false) as Node3D
	if stick == null:
		push_warning("[VectrexControlPanel] control not found: StickPivot")
		return
	_anim.stick_l = {"node": stick, "rest": stick.transform, "pivot": stick.position}


## What the core is sent: the four buttons, and one stick from whichever of the hand's has moved.
static func own_frame(btn: int, alx: int, aly: int, arx: int, ary: int) -> Dictionary:
	var out := {"btn": 0, "alx": alx, "aly": aly, "arx": 0, "ary": 0}
	for b: int in BUTTONS:
		out["btn"] = int(out["btn"]) | (btn & (1 << b))
	if maxi(absi(alx), absi(aly)) < DEAD:
		if maxi(absi(arx), absi(ary)) >= DEAD:
			out["alx"] = arx
			out["aly"] = ary
		elif btn & DPAD:
			var x := ((btn >> ControllerBindings.JOYPAD_RIGHT) & 1) - ((btn >> ControllerBindings.JOYPAD_LEFT) & 1)
			var y := ((btn >> ControllerBindings.JOYPAD_DOWN) & 1) - ((btn >> ControllerBindings.JOYPAD_UP) & 1)
			out["alx"] = x * ANALOG_SCALE
			out["aly"] = y * ANALOG_SCALE
	return out


func _send_joypad(btn: int, alx: int, aly: int, arx: int, ary: int) -> void:
	var f := own_frame(btn, alx, aly, arx, ary)
	super._send_joypad(f["btn"], f["alx"], f["aly"], 0, 0)


func _deliver_joypad(pad: Dictionary) -> void:
	# A poked cap joined after _send_joypad's own turn.
	pad.merge(own_frame(int(pad["btn"]), int(pad["alx"]), int(pad["aly"]), int(pad["arx"]), int(pad["ary"])), true)
	last_sent = pad.duplicate()
	super._deliver_joypad(pad)


func _add_cable_to_scene() -> void:
	super()
	dress_cord(_cable_plug, _cable_rope, plug_mesh_path)


# ── the cord's end ───────────────────────────────────────────────────────────

## The Vectrex's own right-angled plug on a cord, unless a mod has named a model for it.
static func dress_cord(plug: ControllerPlug, rope: VerletRope, model_path: String) -> void:
	if plug == null or rope == null:
		return
	rope.rope_color = CORD
	if model_path.is_empty():
		var shape := plug_shape()
		plug.set_plug_shape(shape["mesh"], shape["exit"])
		rope.end_anchor_offset = plug.cable_anchor


## RetroXR-models' gce/vectrex/controller-plug as plain blocks (30.25 x 13.8 x 31.6 mm): a female DE-9
## in a molded nose, the block behind it with its lower corners cut, and the cord out of its side.
static func plug_shape() -> Dictionary:
	if not _plug.is_empty():
		return _plug
	var black := Color8(24, 24, 25)
	var paint := {"light": black, "body": black, "groove": black.darkened(0.4), "cavity": Color(0.02, 0.02, 0.02)}
	var draw := func(s: ConnectorShapes.Sink) -> Dictionary:
		ConnectorShapes.dsub_plug(s, "E", false, {"molded": true, "hood": "none", "nose": 8.0})
		ConnectorShapes.slab(s, "body", PackedVector2Array([Vector2(-5.75, -4.4), Vector2(5.75, -4.4), Vector2(9.15, -2.3), Vector2(9.15, 4.75),
			Vector2(-9.15, 4.75), Vector2(-9.15, -2.3)]), -19.2, 0.0, false)
		ConnectorShapes.slab(s, "body", ConnectorShapes.rrect(18.5, 13.8, 2.0, 2, Vector2(0.0, -0.2)), -23.6, -19.2, false)
		var side := Basis.looking_at(Vector3.RIGHT, Vector3.UP)
		var boot := ConnectorShapes.Sink.new(s.sts, s.xf * Transform3D(side, Vector3(9.15, 0.4, -16.4) * MM), s.colors)
		ConnectorShapes.post(boot, "body", Vector2.ZERO, 4.35, 0.0, -11.75, 14, 3.6)
		s.tris += boot.tris
		return {"exit": Transform3D(side, Vector3(21.0, 0.4, -16.4) * MM)}
	var out := ConnectorShapes.mesh_of(draw, paint)
	_plug = {"mesh": out["mesh"], "exit": out["exit"], "tris": out["tris"]}
	print("[Connectors] built the Vectrex's DE-9 plug: %d triangles" % int(out["tris"]))
	return _plug


# ── the stand-in ─────────────────────────────────────────────────────────────

func _build_shell() -> void:
	var model := get_node_or_null("Model") as Node3D
	if model == null or model.get_child_count() > 0:
		return          # a mod's model is in place
	var paint := {"case": CASE, "gloss": GLOSS, "knob": KNOB, "ink": INK}
	var face := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(TILT)), Vector3(0.0, 29.56, -1.43) * MM)
	var draw := func(s: ConnectorShapes.Sink) -> Dictionary:
		# The wedge, its profile drawn across X (the sink's x is -Z here, its z is X).
		var across := Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)
		var wedge := ConnectorShapes.Sink.new(s.sts, Transform3D(across, Vector3.ZERO), s.colors)
		ConnectorShapes.slab(wedge, "case", PackedVector2Array([Vector2(3.0, 0.8), Vector2(62.0, 0.8), Vector2(72.9, 16.9), Vector2(70.4, 40.8),
			Vector2(1.43, 29.56), Vector2(0.2, 1.7)]), -98.4, 98.4, false)
		# The sheet and what stands on it, in the face's own frame: x along, z down the slope, y out of it.
		var top := ConnectorShapes.Sink.new(s.sts, face, s.colors)
		ConnectorShapes.box(top, "gloss", Vector3(-93.0, -0.5, -63.3), Vector3(91.7, 0.15, -8.0), ["-y"])
		for x: float in BUTTON_X:
			ConnectorShapes.box(top, "case", Vector3(x - 9.3, 0.0, -43.2), Vector3(x + 9.3, 0.7, -24.6), ["-y"])
		ConnectorShapes.box(top, "ink", Vector3(-82.0, 0.0, -57.5), Vector3(76.0, 0.25, -56.9), ["-y"])
		ConnectorShapes.box(s, "gloss", Vector3(1.4, 21.0, -72.0), Vector3(10.2, 46.0, -56.5))
		s.tris += wedge.tris + top.tris
		return {}
	var body := ConnectorShapes.mesh_of(draw, paint)
	VectrexParts.hang(model, "Body", body["mesh"], Transform3D.IDENTITY)
	for i in 4:
		var pivot := Node3D.new()
		pivot.name = "Button%dPivot" % (i + 1)
		model.add_child(pivot)
		pivot.transform = Transform3D(face.basis, Vector3(BUTTON_X[i], BUTTON_Y, BUTTON_Z) * MM)
		var cap := ConnectorShapes.mesh_of(func(s: ConnectorShapes.Sink) -> void:
			_drum(s, "gloss", 8.0, -4.0, 0.0), paint)
		VectrexParts.hang(pivot, "Button%d" % (i + 1), cap["mesh"], Transform3D.IDENTITY)
		_words(model, str(i + 1), face * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(BUTTON_X[i], 0.4, -16.5) * MM))
	# The stick turns on StickPivot, which stands square to the table; the stick leans with the face.
	var stick := Node3D.new()
	stick.name = "StickPivot"
	model.add_child(stick)
	stick.position = STICK_AT * MM
	var lever := ConnectorShapes.mesh_of(func(s: ConnectorShapes.Sink) -> void:
		_drum(s, "case", 4.3, 2.0, 9.0)
		_drum(s, "knob", 1.4, 9.0, 11.0)
		_drum(s, "knob", 4.6, 11.0, 30.8), paint)
	VectrexParts.hang(stick, "Stick", lever["mesh"], Transform3D(face.basis, Vector3.ZERO))
	print("[VectrexControlPanel] %s: built, %d triangles in its body" % [name, int(body["tris"])])


## A round post standing on the sink's Y from `y0` to `y1` (ConnectorShapes.post stands on Z).
static func _drum(s: ConnectorShapes.Sink, role: String, r: float, y0: float, y1: float) -> void:
	var up := ConnectorShapes.Sink.new(s.sts, s.xf * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO), s.colors)
	ConnectorShapes.post(up, role, Vector2.ZERO, r, y0, y1, 16)
	s.tris += up.tris


static func _words(parent: Node3D, text: String, at: Transform3D) -> void:
	var l := Label3D.new()
	l.name = "Legend"
	l.text = text
	l.font_size = 48
	l.pixel_size = 0.0045 / 48.0
	l.outline_size = 0
	l.modulate = INK
	l.shaded = true
	l.double_sided = false
	parent.add_child(l)
	l.transform = at
