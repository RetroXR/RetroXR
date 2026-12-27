## RetroSystemModelPocketDevice — a pocket machine whose whole face is keys: the TI-83, the Wenquxing NC1020, the
## MORAL i9 phone. docs/dev/ti83.md, nc1020.md, coolbar.md.
##
## One script behind each machine's own stand-in and a mod's detailed shell. With no "Shell" in its scene it builds the
## stand-in (_build_stand_in); a mod's scene brings a shell with the same node names. The subclass says what the machine
## is, as tables in the SHELL's frame: +X the player's right, +Y up the face, +Z out of it. _lay_down turns that frame to
## every handheld's (lying flat, face up, top edge toward -Z), the middle of `rest_box` on this node.
##
## THE KEYS. Each is a VRButton on its cap, so a fingertip and a pointer both press it whether the machine is held or
## lying on a table; the cap is moved here. A key's row says what this machine's core reads for it:
##   uv    a touch on the core's picture, which draws the keypad itself (0..1)
##   code  a keyboard key (RETROK_*)
##   bit   a RetroPad button
##   act   something of the machine's own (power, volume), given to _act
## and `pad`, the RetroPad button the core itself takes for that key, so the cap goes in with it. A row with none of
## these has no input behind it: it gives under a finger and sends nothing.
class_name RetroSystemModelPocketDevice
extends RetroSystemModelHandheld

const LINK_PORT := preload("res://Scenes/Objects/cables/link_port.tscn")
const DC_PORT := preload("res://Scenes/Objects/cables/gbc_dc_port.tscn")
## A tap lasts at least this long for the core, which looks once a frame.
const TAP_S := 0.12
const CAP_TIME := 0.045
const LEGEND_SEEN := 1.5
const PIECE_MARGIN := 0.0005
## The picture stands this far off the shell's own blank panel.
const SCREEN_LIFT := 0.00006

## The console body as it lies, shell frame, meters: centers the shell and is body_size.
var rest_box := AABB(Vector3(-0.04, 0, -0.01), Vector3(0.08, 0.16, 0.02))
## The live picture: its size, and its pose in the frame of the screen's parent.
var picture_size := Vector2(0.05, 0.035)
var picture_pose := Transform3D.IDENTITY
## The panel with nothing running, in any shell: a detailed one's is a blank for the picture.
var panel_look := paint(Color(0.45, 0.5, 0.42), 0.5)
## How near a fingertip's end presses a key.
var key_reach := 0.004
var key_meta := &"pocket_key"

## name -> {name, node, rest, axis, travel, uv, code, bit, pad, act, button, sent, since, touched, in, want}
var keys := {}
var _by_code := {}
var _down := {}          # name -> true: keys a finger or a pointer is on
var _moving := {}        # name -> true: caps not where they should be
var _core_down := {}     # name -> true: keys the core has from somewhere else
var _pad := 0
var _keys_live := true
var _case_zone: Node = null
var _stand_in := false


# ── what a machine says about itself ──

## The stand-in's shell, its nodes named as the detailed shell's are.
func _build_stand_in() -> Node3D:
	return Node3D.new()


## [node, action] rows, `action` as in this file's head, and: `axis`, the way it goes in, and `up`, up its face, both in
## its parent's frame; `travel`; `also`, other key codes that move it; `id` and `half`, for two keys on one rocker.
func _key_rows() -> Array:
	return []


## A key with an `act`: down on the press, up when the finger is off it.
func _act(_key: Dictionary, _pressed: bool) -> void:
	pass


## Every press of a key, from a finger, a keyboard or a pad, before it is sent.
func _note_press(_key: Dictionary) -> void:
	pass


## Collision boxes in the shell's frame, meters. `pointer` true: what a pointer meets, which must stay off anything that
## is aimed at behind it (a battery bay).
func _pieces(_pointer: bool) -> Array[AABB]:
	return [rest_box]


## A machine shut in its case, or out of it.
func _on_case(_inside: bool) -> void:
	pass


# ── the shell ──

func _ready() -> void:
	if get_node_or_null("Shell") == null:
		_stand_in = true
		var made := _build_stand_in()
		made.name = "Shell"
		add_child(made)
	var quad := MeshInstance3D.new()
	quad.name = "HandheldScreen"
	quad.mesh = QuadMesh.new()
	(quad.mesh as QuadMesh).size = picture_size
	add_child(quad)
	var down := Basis(Vector3.RIGHT, -PI * 0.5)
	(get_node("Shell") as Node3D).transform = Transform3D(down, -(down * rest_box.get_center()))
	super()


func _part(node_name: String) -> Node3D:
	return _glb.find_child(node_name, true, false) as Node3D if _glb != null else null


## A point or direction of the shell's frame in this node's.
func shell_point(at: Vector3) -> Vector3:
	return _glb.transform * at if _glb != null else at


func shell_dir(dir: Vector3) -> Vector3:
	return _glb.transform.basis * dir if _glb != null else dir


func _on_shell_ready() -> void:
	if _glb == null:
		return
	body_size = Vector3(rest_box.size.x, rest_box.size.z, rest_box.size.y)
	_place_screen()
	for row: Array in _key_rows():
		_add_key(str(row[0]), row[1])
	print("[Pocket] %s: %d keys" % [name, keys.size()])


## The live picture lies on the shell's own panel, and shows the panel's own look with nothing running.
func _place_screen() -> void:
	var panel := _part("Screen") as MeshInstance3D
	if panel == null or _screen == null:
		return
	panel.material_override = panel_look
	_screen_off_material = panel_look
	_screen.set_surface_override_material(0, _screen_off_material)
	_screen.get_parent().remove_child(_screen)
	panel.get_parent().add_child(_screen)
	_screen.transform = picture_pose.translated_local(Vector3(0, 0, SCREEN_LIFT))
	screen_size = picture_size


# ── the keys ──

func _add_key(node_name: String, action: Dictionary) -> void:
	var node := _part(node_name)
	if node == null:
		push_warning("[Pocket] %s: no key %s" % [name, node_name])
		return
	var cap := node as MeshInstance3D
	if cap == null:
		var found := node.find_children("*", "MeshInstance3D", true, false)
		cap = found[0] as MeshInstance3D if not found.is_empty() else null
	if cap == null:
		return
	var axis: Vector3 = (action.get("axis", Vector3.FORWARD) as Vector3).normalized()
	node_name = str(action.get("id", node_name))
	var key := {"name": node_name, "node": node, "rest": node.transform, "axis": axis,
		"travel": float(action.get("travel", 0.001)), "uv": action.get("uv"), "code": int(action.get("code", -1)),
		"bit": int(action.get("bit", -1)), "pad": int(action.get("pad", -1)), "act": str(action.get("act", "")),
		"sent": false, "since": 0.0, "in": 0.0}
	keys[node_name] = key
	if int(key["code"]) >= 0:
		_by_code[int(key["code"])] = node_name
	for also: int in action.get("also", []):
		_by_code[also] = node_name

	# The button faces out of the cap, square to it, and is as wide as it.
	var y := action.get("up", Vector3.UP) as Vector3
	var facing := Basis((y.cross(-axis)).normalized(), y, -axis)
	var turn := node.transform.basis.orthonormalized()
	var box := _box_in(cap, node, facing)
	# One end of a rocker: +1 its upper half, -1 its lower.
	var half := int(action.get("half", 0))
	if half != 0:
		box.size.y *= 0.5
		if half > 0:
			box.position.y += box.size.y
	var button := VRButton.new()
	button.name = node_name + "Button"
	button.trigger_radius = float(action.get("reach", key_reach))
	button.depress_depth = 0.0
	button.state_tint = false
	button.set_meta(key_meta, keys.size() - 1)
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	col.shape = BoxShape3D.new()
	(col.shape as BoxShape3D).size = box.size + Vector3(0, 0, 0.0006)
	col.position = Vector3(0, 0, -box.size.z * 0.5 + 0.0003)
	button.add_child(col)
	var speck := MeshInstance3D.new()
	speck.name = "ButtonMesh"
	speck.mesh = BoxMesh.new()
	(speck.mesh as BoxMesh).size = Vector3.ONE * 0.001
	speck.visible = false
	button.add_child(speck)
	node.get_parent().add_child(button)
	var top := facing * Vector3(box.get_center().x, box.get_center().y, box.end.z)
	button.transform = Transform3D(turn * facing, node.transform * top)
	button.set_outline_mesh(cap)
	button.depress_axis = Vector3.FORWARD
	button.press_gate = func(_tip: Vector3) -> bool: return _keys_live
	button.button_pressed.connect(_on_button.bind(key))
	key["button"] = button
	key["cap"] = cap


## A cap's bounds along `facing`'s axes, in the key node's frame.
func _box_in(cap: MeshInstance3D, node: Node3D, facing: Basis) -> AABB:
	var to_node := Transform3D.IDENTITY
	var n: Node3D = cap
	while n != node:
		to_node = n.transform * to_node
		n = n.get_parent() as Node3D
	var into := Transform3D(facing.inverse(), Vector3.ZERO) * to_node
	if facing.is_equal_approx(Basis.IDENTITY) and to_node.basis.is_equal_approx(Basis.IDENTITY):
		return into * cap.get_aabb()
	var out := AABB()
	var first := true
	for v in cap.mesh.get_faces():
		var p := into * v
		out = AABB(p, Vector3.ZERO) if first else out.expand(p)
		first = false
	return out


## The key buttons, for tests and probes.
func key_buttons() -> Array[VRButton]:
	var out: Array[VRButton] = []
	for key: Dictionary in keys.values():
		if key.has("button"):
			out.append(key["button"])
	return out


## The cap of a key button, by the number in the button's `key_meta`.
func cap_of(which: int) -> MeshInstance3D:
	var key: Dictionary = keys.values()[which] if which >= 0 and which < keys.size() else {}
	return key.get("cap") as MeshInstance3D


## Every key in or out of play: a shut lid, a case over them.
func set_keys_live(on: bool) -> void:
	if _keys_live == on:
		return
	_keys_live = on
	for button in key_buttons():
		button.set_interactive(on)
	if not on:
		_release_all()


func _powered() -> bool:
	return _host != null and is_instance_valid(_host) and bool(_host.get("is_powered_on"))


func _on_button(key: Dictionary) -> void:
	var key_name: String = key["name"]
	key["since"] = Time.get_ticks_msec() / 1000.0
	if _down.has(key_name):
		return
	_down[key_name] = true
	_moving[key_name] = true
	if _powered():
		_note_press(key)
	if not str(key["act"]).is_empty():
		_act(key, true)
	elif _powered():
		_send(key, true)


func _send(key: Dictionary, down: bool) -> void:
	if bool(key["sent"]) == down:
		return
	key["sent"] = down
	if _host == null or not is_instance_valid(_host):
		return
	if key["uv"] is Vector2:
		if _host.has_method("feed_touch_point"):
			_host.call("feed_touch_point", 0, 0, key["uv"], down)
	elif int(key["code"]) >= 0 and _host.has_method("_core_key"):
		_host.call("_core_key", int(key["code"]), down)


func _release_all() -> void:
	for key_name: String in _down.keys():
		var key: Dictionary = keys[key_name]
		_send(key, false)
		_moving[key_name] = true
	_down.clear()
	for key_name: String in _core_down.keys():
		_moving[key_name] = true
	_core_down.clear()


func _process(delta: float) -> void:
	super(delta)
	if not _down.is_empty():
		var now := Time.get_ticks_msec() / 1000.0
		for key_name: String in _down.keys():
			var key: Dictionary = keys[key_name]
			if (key["button"] as VRButton).is_held() or now - float(key["since"]) < TAP_S:
				continue
			_down.erase(key_name)
			_moving[key_name] = true
			if str(key["act"]).is_empty():
				_send(key, false)
			else:
				_act(key, false)
	if not _moving.is_empty():
		_move_caps(delta)


func _move_caps(delta: float) -> void:
	for key_name: String in _moving.keys():
		var key: Dictionary = keys[key_name]
		var pad := int(key["pad"]) if int(key["pad"]) >= 0 else int(key["bit"])
		var pressed := _down.has(key_name) or _core_down.has(key_name) or (pad >= 0 and (_pad >> pad) & 1 == 1)
		var want := 1.0 if pressed else 0.0
		var at := move_toward(float(key["in"]), want, delta / CAP_TIME)
		key["in"] = at
		_pose_key(key, at)
		if is_equal_approx(at, want):
			_moving.erase(key_name)


## A cap `at` of the way in, 0..1.
func _pose_key(key: Dictionary, at: float) -> void:
	var rest: Transform3D = key["rest"]
	(key["node"] as Node3D).transform = Transform3D(rest.basis,
		rest.origin + (key["axis"] as Vector3) * float(key["travel"]) * at)


## A key reached the core from anywhere (a keyboard bound to the machine too): its cap goes with it.
func on_core_key(retrok: int, down: bool) -> void:
	var key_name := str(_by_code.get(retrok, ""))
	if key_name.is_empty():
		return
	if down and not _down.has(key_name):
		_note_press(keys[key_name])
	if down:
		_core_down[key_name] = true
	else:
		_core_down.erase(key_name)
	_moving[key_name] = true


## The keys that are RetroPad buttons join the pad's own.
func poke_merge(btn: int, alx: int, aly: int, arx: int, ary: int, _axis_scale: int) -> Dictionary:
	for key_name: String in _down:
		var bit := int(keys[key_name]["bit"])
		if bit >= 0:
			btn |= 1 << bit
	return {"btn": btn, "alx": alx, "aly": aly, "arx": arx, "ary": ary}


func animate_controls(btn: int, _lstick: Vector2, _rstick: Vector2) -> void:
	if btn == _pad:
		return
	var changed := btn ^ _pad
	var pressed := changed & btn
	_pad = btn
	for key: Dictionary in keys.values():
		var pad := int(key["pad"])
		if pad >= 0 and (pressed >> pad) & 1 == 1:
			_note_press(key)
		if pad < 0:
			pad = int(key["bit"])
		if pad >= 0 and (changed >> pad) & 1 == 1:
			_moving[key["name"]] = true


func on_power_off() -> void:
	super()
	_release_all()
	_pad = 0
	for key_name: String in keys:
		_moving[key_name] = true


# ── the body ──

## Its own keys are its power switch.
func has_eject_button() -> bool:
	return false


func configure_buttons(_power_btn: VRButton, _reset_btn: VRButton, _eject_btn: VRButton) -> void:
	pass


## The cabinet's nameplate would lie across the keys; the shell carries what the machine was printed with.
func prints_own_name() -> bool:
	return true


func configure_handheld_controls(host: Node3D) -> void:
	super(host)
	if host.has_signal("picked_up"):
		host.connect("picked_up", func(_what: Variant) -> void: _check_case.call_deferred())
		host.connect("dropped", func(_what: Variant) -> void: _check_case.call_deferred())
	_check_case.call_deferred()


## In its case (a ConsoleStand's row): the case covers it.
func _check_case() -> void:
	if _host == null or not is_instance_valid(_host) or not _host.has_method("get_picked_up_by"):
		return
	var holder: Variant = _host.call("get_picked_up_by")
	var zone: Node = holder as Node if holder is Node else null
	if zone != null and not (zone.get_parent() is ConsoleStand):
		zone = null
	if zone == _case_zone:
		return
	_case_zone = zone
	print("[Pocket] %s: %s" % [_host.name, "in its case" if zone != null else "out of its case"])
	_on_case(zone != null)


func in_case() -> bool:
	return is_instance_valid(_case_zone)


func configure_handheld_body(host: Node3D) -> void:
	super(host)
	# A body of several convex pieces that reports no contacts sank up to 12 mm into what it lay on; reporting them, it
	# rests on its surface (measured 2026-12-26, mods/probes/pocket_device_probe.gd).
	if host is RigidBody3D:
		(host as RigidBody3D).max_contacts_reported = maxi((host as RigidBody3D).max_contacts_reported, 8)
	for body: Node3D in [host, host.get_node_or_null("PointerArea") as Node3D]:
		if body == null:
			continue
		var hulls := _hulls(body != host)
		var frame := body.global_transform.affine_inverse() * _glb.global_transform
		var first := body.get_node_or_null("CollisionShape3D") as CollisionShape3D
		for i in hulls.size():
			var col := first if i == 0 and first != null else CollisionShape3D.new()
			if col != first:
				col.name = "ShellPiece%d" % i
				body.add_child(col)
			col.shape = _hull_shape(hulls[i], PIECE_MARGIN)
			col.transform = frame


## The same pieces as the corners of convex ones, in the shell's frame: for a shell that tapers.
func _hulls(pointer: bool) -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	for box in _pieces(pointer):
		var points := PackedVector3Array()
		for i in 8:
			points.append(box.get_endpoint(i))
		out.append(points)
	return out


static func _hull_shape(points: PackedVector3Array, margin: float) -> ConvexPolygonShape3D:
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	shape.margin = margin
	return shape


## The shell's own mouths, `out` the way a plug comes out, in the shell's frame. `up` is a seated plug's own up, in this
## node's: a right-angled plug's cord leaves away from it.
func _add_port(scene: PackedScene, port_name: String, connector: StringName, at: Vector3, out: Vector3,
		up := Vector3.UP) -> Node3D:
	var port := scene.instantiate() as Node3D
	port.name = port_name
	port.set("connector", connector)
	# The shell has the mouth: the socket's own block stands out of a thin side. (A stand-in shows a dark one.)
	var block_mesh := port.get_node_or_null("LinkJack") as Node3D
	if block_mesh != null:
		block_mesh.hide()
		if _stand_in:
			_add_card_mouth(Vector3.ONE * 0.0036 - shell_dir(out).abs() * 0.003, at)
	add_child(port)
	var z := shell_dir(out).normalized()
	port.transform = Transform3D(Basis(up.cross(z), up, z), shell_point(at) + z * 0.0002)
	return port


## A dark slot in an edge of the shell, `size` in this node's frame and `at` in the shell's: where a game goes in on a
## machine whose own shell has no such slot.
func _add_card_mouth(size: Vector3, at: Vector3, slope := 0.0) -> void:
	var mouth := MeshInstance3D.new()
	mouth.name = "Mouth"
	var box := BoxMesh.new()
	box.size = size
	mouth.mesh = box
	mouth.material_override = paint(Color(0.02, 0.02, 0.022), 0.9)
	add_child(mouth)
	mouth.position = shell_point(at)
	mouth.rotation_degrees.y = slope


# ── stand-in parts ──

static func paint(color: Color, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m


## A box from `lo` to `hi`, millimeters, in `root`'s frame.
static func block(root: Node3D, part: String, lo: Vector3, hi: Vector3, look: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part
	var box := BoxMesh.new()
	box.size = (hi - lo).abs() * 0.001
	mi.mesh = box
	mi.material_override = look
	mi.position = (lo + hi) * 0.0005
	root.add_child(mi)
	return mi


## A key as the detailed shells build one: `<name>Pivot` at `at`, and on it the cap `<name>`, both in millimeters.
## `mesh` is shared between keys of a size.
static func cap(root: Node3D, key: String, at: Vector3, mesh: Mesh, look: Material, legend := "", ink := Color.WHITE,
		height := 0.0, turn := Basis.IDENTITY) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = key + "Pivot"
	pivot.position = at * 0.001
	root.add_child(pivot)
	var mi := MeshInstance3D.new()
	mi.name = key
	mi.mesh = mesh
	mi.material_override = look
	mi.basis = turn
	pivot.add_child(mi)
	if not legend.is_empty():
		var box := mesh.get_aabb()
		var label := Label3D.new()
		label.name = "Legend"
		label.text = legend
		label.font_size = 48
		label.outline_size = 0
		label.modulate = ink
		label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
		var fits := box.size.x * 0.86 / (0.55 * 48.0 * maxf(1.0, legend.length()))
		label.pixel_size = minf(fits, (height if height > 0.0 else box.size.y * 1000.0 * 0.62) * 0.001 / 48.0)
		label.visibility_range_end = LEGEND_SEEN
		mi.add_child(label)
		label.position = Vector3(0, 0, box.end.z + 0.00008)
	return pivot


static func marker(root: Node3D, part: String, at: Vector3, turn := Basis.IDENTITY) -> Marker3D:
	var m := Marker3D.new()
	m.name = part
	m.transform = Transform3D(turn, at * 0.001)
	root.add_child(m)
	return m


## A cap's mesh, `size` in millimeters, its middle `out` in front of its pivot.
static func cap_mesh(size: Vector3, out: float) -> Mesh:
	var box := BoxMesh.new()
	box.size = size * 0.001
	var st := SurfaceTool.new()
	st.append_from(box, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0, out * 0.001)))
	return st.commit()
