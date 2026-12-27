## AmsoftJy2 -- Amsoft's JY-2 joystick for the Amstrad CPC, a primitive stand-in.
##
## The CX40's arrangement (the stick is the D-pad) with the CPC's two fire buttons, both on the
## grip: the thumb's on the head is fire 1 and the finger's on the cord side fire 2, which cap32
## reads as A and B. Which was which on the real one is not known. The game's X and Y buttons are
## the same two, for the other hand. It sends nothing else (_send_joypad).
##
## The CPC has one JOYSTICK port, and the second player's stick goes in the socket in this one's
## base (SecondJoystickPortAnchor): the plug seated there drives the machine's port 2 while this
## one is in its port 1 (RetroSystem.attach_expanded_controller, as a multitap's sockets do), and
## leaves it when either is pulled. A CPC only: no other machine reads the second row of contacts.
##
## Sizes from RetroXR-models amstrad/cpc/joystick (params.py), the GLB's frame: Y up from the table,
## the player toward +Z, the cord out of -Z. A mod's model goes in as Model with the GLB's own names
## (StickPivot over Stick, FireThumb and FireTrigger; SecondJoystickPortAnchor), before _ready.
class_name AmsoftJy2
extends AnimatedController

const SNAP_ZONE := preload("res://addons/godot-xr-tools/objects/snap_zone.tscn")
const MM := 0.001
const TILT_DEG := 8.0
const FIRE_1 := ControllerBindings.JOYPAD_A
const FIRE_2 := ControllerBindings.JOYPAD_B
const DPAD := (1 << ControllerBindings.JOYPAD_UP) | (1 << ControllerBindings.JOYPAD_DOWN) \
	| (1 << ControllerBindings.JOYPAD_LEFT) | (1 << ControllerBindings.JOYPAD_RIGHT)
const THUMB_IN := Vector3(0.0, -0.957, -0.290)
const TRIGGER_IN := Vector3(0.0, 0.107, 0.994)
## The machine whose JOYSTICK carries a second stick, and the port that one is.
const HOST := "amstradcpc"
const SECOND_PORT := 1

const SHELL := Color8(31, 31, 34)
const GRIP := Color8(24, 24, 27)
const RUBBER := Color8(18, 18, 20)
const FIRE := Color8(214, 62, 44)
const CORD := Color8(26, 26, 28)
const DECK := 35.2
const FLOOR := 8.6
const PIVOT := Vector3(0.0, 27.2, 0.0)
const THUMB := Vector3(0.0, 138.95, 2.2)
const TRIGGER := Vector3(0.0, 121.24, -20.77)
const SOCKET := Vector3(26.85, 16.48, -33.2)
## The grip over the deck: height, half width, and how far it reaches toward the cord and the palm.
const GRIP_RINGS := [[13.0, 12.2, 14.8, 12.4], [15.5, 13.4, 16.3, 13.8], [21.0, 13.9, 16.3, 15.2], [33.0, 15.0, 16.3, 17.5],
	[53.0, 15.4, 16.2, 20.6], [71.8, 13.6, 16.9, 17.9], [86.5, 11.7, 18.4, 13.5], [93.9, 10.9, 19.2, 11.8], [100.6, 10.8, 20.5, 10.9], [106.6, 10.8, 21.7, 10.9]]
## The head's top: its height over the deck at the stick's middle, and its fall toward the player.
const HEAD := 101.7
const HEAD_SLOPE := 0.303
const RIBS := 17
const RIB_FIRST := 16.2
const RIB_PITCH := 4.86

static var _meshes: Dictionary = {}

## The last frame it sent (the tests read it).
var last_sent: Dictionary = {}

var _second_zone: XRToolsSnapZone = null
## The plug in the base's socket, and whether it drives the machine's port 2 now.
var _second_plug: Node3D = null
var _second_bound := false


func _ready() -> void:
	_build_shell()
	super._ready()
	_build_second_socket()


func _cache_meshes() -> void:
	_anim.buttons.clear()
	for row: Array in [["FireThumb", FIRE_1, 0.0010, THUMB_IN], ["FireTrigger", FIRE_2, 0.0012, TRIGGER_IN]]:
		var m := _find_mesh(row[0])
		if m == null:
			push_warning("[AmsoftJy2] control mesh not found: %s" % row[0])
			continue
		_anim.buttons.append({"node": m, "rest": m.transform, "bit": row[1], "depth": row[2], "dir": row[3]})
	var stick := find_child("StickPivot", true, false) as Node3D
	if stick == null:
		push_warning("[AmsoftJy2] control not found: StickPivot")
		return
	_anim.dpad = {"node": stick, "rest": stick.transform, "pivot": stick.position}


func _dpad_tilt_deg() -> float:
	return TILT_DEG


## UP leans the stick away from the player, to -Z.
func _dpad_pitch_sign() -> float:
	return -1.0


## The stick and the two fire buttons are all it has.
static func own_buttons(btn: int) -> int:
	var out := btn & DPAD
	if btn & ((1 << FIRE_1) | (1 << ControllerBindings.JOYPAD_X)):
		out |= 1 << FIRE_1
	if btn & ((1 << FIRE_2) | (1 << ControllerBindings.JOYPAD_Y)):
		out |= 1 << FIRE_2
	return out


func _send_joypad(btn: int, _alx: int, _aly: int, _arx: int, _ary: int) -> void:
	super._send_joypad(own_buttons(btn), 0, 0, 0, 0)


func _deliver_joypad(pad: Dictionary) -> void:
	# A poked cap joined after _send_joypad's own mask.
	pad["btn"] = own_buttons(int(pad["btn"]))
	last_sent = pad.duplicate()
	super._deliver_joypad(pad)


func _add_cable_to_scene() -> void:
	super()
	if plug_mesh_path.is_empty() and _cable_plug != null:
		var shape := ConnectorShapes.amsoft_jy2_plug()
		_cable_plug.set_plug_shape(shape["mesh"], shape["exit"])
		_cable_rope.end_anchor_offset = _cable_plug.cable_anchor
		_cable_rope.rope_color = CORD


# ── the second joystick ──────────────────────────────────────────────────────

func _build_second_socket() -> void:
	var anchor := find_child("SecondJoystickPortAnchor", true, false) as Node3D
	if anchor == null:
		push_warning("[AmsoftJy2] no SecondJoystickPortAnchor on its model: no socket for a second joystick")
		return
	_second_zone = SNAP_ZONE.instantiate() as XRToolsSnapZone
	_second_zone.name = "SecondJoystickPort"
	_second_zone.snap_require = "controller_plug"
	_second_zone.snap_filter = _takes_second
	_second_zone.grab_distance = 0.03
	anchor.add_child(_second_zone)
	# The anchor's +Z goes into the socket; a zone's comes out of it.
	_second_zone.basis = Basis(Vector3.UP, PI)
	_second_zone.has_picked_up.connect(_on_second_seated)
	# has_dropped carries no argument (see RetroMultitap): _second_plug remembers.
	_second_zone.has_dropped.connect(_on_second_pulled)


## A joystick's own DE-9, or a generic pad's plug; never this one's own cord, nor an adapter's lead.
func _takes_second(obj: Node3D) -> bool:
	var fits := Connectors.of(obj)
	if not fits.is_empty() and fits != str(Connectors.CONTROLLER_PORTS.get(HOST, "")):
		return false
	var far := SystemPorts.controller_of(obj)
	return far != self and not far is FourPlayerAdapter and not far is RetroMultitap


func _on_second_seated(plug: Node3D) -> void:
	_second_plug = plug
	print("[AmsoftJy2] %s: %s in its second joystick socket" % [name, plug.name])
	_join_second()


func _on_second_pulled() -> void:
	print("[AmsoftJy2] %s: its second joystick socket emptied" % name)
	_part_second()
	_second_plug = null


## The plug in the socket becomes the machine's port 2, when this stick is in the port 1 of one
## that reads it.
func _join_second() -> void:
	if _second_bound or not is_instance_valid(_second_plug):
		return
	var sys := get_connected_system()
	if sys == null or sys.systemid != HOST or _port_index != 0:
		print("[AmsoftJy2] %s: the second joystick reaches no port (%s)" % [name,
			"this one is in no machine" if sys == null else "%s port %d" % [sys.systemid, _port_index + 1]])
		return
	if sys.port_holder(SECOND_PORT) != null:
		print("[AmsoftJy2] %s: port 2 of %s is taken" % [name, sys.name])
		return
	_second_bound = true
	print("[AmsoftJy2] %s: the second joystick is player 2 of %s" % [name, sys.name])
	sys.attach_expanded_controller(SECOND_PORT, _second_plug)


func _part_second() -> void:
	if not _second_bound:
		return
	_second_bound = false
	var sys := get_connected_system()
	if sys != null and is_instance_valid(_second_plug):
		print("[AmsoftJy2] %s: the second joystick left port 2 of %s" % [name, sys.name])
		sys.detach_expanded_controller(SECOND_PORT, _second_plug)


func on_plugged_in(system: RetroSystem, port_index: int) -> void:
	super(system, port_index)
	_join_second()


func on_unplugged() -> void:
	_part_second()
	super()


func _exit_tree() -> void:
	_part_second()
	super()


## The device whose plug is in the base's socket, or null (ScenePersistence).
func second_joystick() -> Node3D:
	return SystemPorts.controller_of(_second_plug)


## Seat a saved second joystick, once its cord exists (made a frame after it spawns).
func restore_second_joystick(peripheral: Node, tries := 8) -> void:
	if not is_instance_valid(peripheral) or _second_zone == null:
		return
	var plug := peripheral.call("get_plug") as Node3D if peripheral.has_method("get_plug") else null
	if plug != null and plug.is_inside_tree():
		if not is_instance_valid(_second_zone.picked_up_object):
			_second_zone.pick_up_object(plug)
	elif tries > 0:
		restore_second_joystick.call_deferred(peripheral, tries - 1)
	else:
		push_warning("[AmsoftJy2] %s: the second joystick's cord never appeared; left out" % name)


# ── the stand-in ─────────────────────────────────────────────────────────────

func _build_shell() -> void:
	var model := get_node_or_null("Model") as Node3D
	if model == null or model.get_child_count() > 0:
		return          # a mod's model is in place
	if _meshes.is_empty():
		_draw()
	_part(model, "Body", Vector3.ZERO)
	var stick := Node3D.new()
	stick.name = "StickPivot"
	model.add_child(stick)
	stick.position = PIVOT * MM
	_part(stick, "Stick", Vector3.ZERO)
	_part(stick, "FireThumb", THUMB - PIVOT)
	_part(stick, "FireTrigger", TRIGGER - PIVOT)
	var socket := Node3D.new()
	socket.name = "SecondJoystickPortAnchor"
	model.add_child(socket)
	socket.position = SOCKET * MM
	print("[AmsoftJy2] %s: the JY-2 built" % name)


static func _part(parent: Node3D, part: String, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.name = part
	mi.mesh = _meshes[part]
	parent.add_child(mi)
	mi.position = at * MM


## The four meshes, drawn once with UnitBody's tools and shared by every JY-2.
static func _draw() -> void:
	var b := UnitBody.new()
	var shell := [UnitBody.SOLID, SHELL]
	var gloss := [UnitBody.GLOSS, GRIP]
	var cavity := [UnitBody.CAVITY, Color8(4, 4, 4)]
	# The base: a lozenge lying on its side, round at its two ends and flat before and behind, a
	# saddle over each end and a seam all round. Drawn upright, then laid down (Y goes +Z, Z goes down).
	var seam := [UnitBody.SOLID, SHELL.darkened(0.55)]
	var tall := DECK - FLOOR
	b._xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	b.loft(shell, UnitBody.rrect(-43.5, 43.5, -DECK, -FLOOR, _four(tall * 0.5 - 0.5), 8),
		[Vector2(-33.2, 2.8), Vector2(-32.4, 0.9), Vector2(-30.4, 0.0), Vector2(30.4, 0.0), Vector2(32.4, 0.9), Vector2(33.2, 2.8)])
	for s: float in [-1.0, 1.0]:
		var saddle := PackedVector2Array()
		for p in UnitBody.rrect(-46.2, 46.2, -DECK - 1.5, -FLOOR + 1.5, _four(tall * 0.5 + 1.0), 8):
			var q := Vector2(maxf(p.x, 23.5), p.y) if s > 0.0 else Vector2(minf(p.x, -23.5), p.y)
			if saddle.is_empty() or saddle[saddle.size() - 1].distance_to(q) > 0.01:
				saddle.append(q)
		b.loft(shell, saddle, [Vector2(-18.9, 0.8), Vector2(-18.1, 0.0), Vector2(21.2, 0.0), Vector2(22.0, 0.8)])
	b._xf = Transform3D.IDENTITY
	b.loft(seam, UnitBody.rrect(-43.55, 43.55, -33.25, 33.25, _four(2.8), 3), [Vector2(21.45, 0.0), Vector2(22.05, 0.0)])
	b.loft(seam, UnitBody.rrect(-46.25, 46.25, -18.95, 22.05, _four(0.8), 2), [Vector2(21.45, 0.0), Vector2(22.05, 0.0)])
	for x: float in [-23.9, 23.9]:
		for z: float in [-17.1, 17.1]:
			_turned(b, [UnitBody.SOLID, Color8(20, 20, 22)], Vector3(x, 0.0, z), [[0.0, 13.3], [1.0, 13.3], [6.4, 6.2], [FLOOR + 0.5, 6.2]], 20)
	_turned(b, gloss, Vector3(0.0, DECK, 0.0), [[0.0, 17.2], [0.8, 17.0], [2.2, 15.0], [2.6, 13.6], [2.2, 12.2], [0.1, 11.4]], 28)
	# The cord's relief, and the second joystick's socket with its nine pins.
	for l: Array in [[-33.0, -36.2, 5.6, 4.6], [-36.9, -38.3, 4.5, 4.3], [-39.0, -40.4, 4.2, 4.0], [-41.1, -43.4, 3.9, 3.6]]:
		_spool(b, shell, Vector2(0.0, 27.3), l)
	b.tube([UnitBody.SOLID, SHELL.darkened(0.3)], Vector3(0.0, 27.3, -33.0), Vector3.FORWARD, 3.5, 10.3, 12)
	b.face(cavity, SOCKET.x - 8.4, SOCKET.x + 8.4, SOCKET.y - 4.2, SOCKET.y + 4.2, SOCKET.z - 0.06, Vector3.FORWARD)
	for i in 9:
		var row := Vector2((float(i) - 2.0) * 2.7432, 1.42) if i < 5 else Vector2((float(i) - 6.5) * 2.7432, -1.42)
		b.tube([UnitBody.METAL, Color8(214, 210, 200)], Vector3(SOCKET.x + row.x, SOCKET.y + row.y, SOCKET.z - 0.06), Vector3.FORWARD, 0.5, 0.06, 6)
	_meshes["Body"] = b._flush()

	b._at = PIVOT
	_turned(b, [UnitBody.SOLID, RUBBER], Vector3.ZERO, [[25.6, 11.3], [DECK + 1.0, 11.0], [DECK + 2.0, 9.2], [DECK + 13.5, 11.0]], 20)
	_grip(b, gloss)
	b.tube(cavity, Vector3(-15.3, DECK + 30.0, -1.0), Vector3.LEFT, 2.2, 0.35, 12)
	b.tube(cavity, Vector3(-12.1, DECK + 82.5, -1.0), Vector3.LEFT, 2.2, 0.35, 12)
	_meshes["Stick"] = b._flush()

	var fire := [UnitBody.GLOSS, FIRE]
	b._at = Vector3.ZERO
	b._xf = Transform3D(Basis(Vector3.RIGHT, atan(HEAD_SLOPE)), Vector3.ZERO)
	_cap(b, fire, 7.6, 5.4, 0.0, -3.4)
	_meshes["FireThumb"] = b._flush()
	# A long face below, a shorter slope above, out of the cord side.
	b._xf = Transform3D(Basis(Vector3.RIGHT, -0.107) * Basis(Vector3.UP, -PI * 0.5), Vector3.ZERO)
	b.extrude(fire, PackedVector2Array([Vector2(4.2, -8.2), Vector2(0.9, -8.2), Vector2(0.0, -7.2), Vector2(-0.9, 1.8), Vector2(0.6, 8.0), Vector2(4.2, 8.2)]), -5.3, 5.3)
	_meshes["FireTrigger"] = b._flush()


static func _four(r: float) -> Array:
	return [r, r, r, r]


## A shape turned round the upright through `at`: rows of [height over it, radius].
static func _turned(b: UnitBody, paint: Array, at: Vector3, rows: Array, segs: int) -> void:
	for k in rows.size() - 1:
		var y0 := float(rows[k][0])
		var y1 := float(rows[k + 1][0])
		var r0 := float(rows[k][1])
		var r1 := float(rows[k + 1][1])
		for i in segs:
			var u := Vector3(cos(TAU * float(i) / segs), 0.0, sin(TAU * float(i) / segs))
			var v := Vector3(cos(TAU * float(i + 1) / segs), 0.0, sin(TAU * float(i + 1) / segs))
			var lift := Vector3.UP * (r0 - r1)
			var nu := (u * (y1 - y0) + lift).normalized()
			var nv := (v * (y1 - y0) + lift).normalized()
			if y1 < y0:
				nu = -nu
				nv = -nv
			var up0 := at + Vector3.UP * y0
			var up1 := at + Vector3.UP * y1
			b.tri(paint, up0 + u * r0, up1 + u * r1, up1 + v * r1, nu, nu, nv, nu + nv)
			b.tri(paint, up0 + u * r0, up1 + v * r1, up0 + v * r0, nu, nv, nv, nu + nv)


## A short cone along Z at (x, y): [z near, z far, radius near, radius far], its far end closed.
static func _spool(b: UnitBody, paint: Array, at: Vector2, l: Array) -> void:
	var z0 := float(l[0])
	var z1 := float(l[1])
	for i in 14:
		var u := Vector3(cos(TAU * float(i) / 14), sin(TAU * float(i) / 14), 0.0)
		var v := Vector3(cos(TAU * float(i + 1) / 14), sin(TAU * float(i + 1) / 14), 0.0)
		var a := Vector3(at.x, at.y, z0)
		var c := Vector3(at.x, at.y, z1)
		b.tri(paint, a + u * float(l[2]), c + u * float(l[3]), c + v * float(l[3]), u, u, v, u + v)
		b.tri(paint, a + u * float(l[2]), c + v * float(l[3]), a + v * float(l[2]), u, v, v, u + v)
		b.tri(paint, c, c + u * float(l[3]), c + v * float(l[3]), Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD)


## A button's cap: `hw` x `hd` half sizes, its top at `y1` with a small round, down to `y0`.
static func _cap(b: UnitBody, paint: Array, hw: float, hd: float, y1: float, y0: float) -> void:
	b.loft(paint, UnitBody.rrect(-hw, hw, -hd, hd, [1.5, 1.5, 1.5, 1.5], 3), [Vector2(y0, 0.0), Vector2(y1 - 0.6, 0.0), Vector2(y1 - 0.15, 0.3), Vector2(y1, 0.8)])


## The grip: rounded rings up from its foot, seventeen ribs across the cord side and the flanks,
## and the head cut off by a face that falls toward the player.
static func _grip(b: UnitBody, paint: Array) -> void:
	const N := 36
	var heights: Array = [[12.8, -1.5], [13.4, -0.4], [14.6, 0.0]]          # [height, how far the ribs' side is pushed out]
	for i in RIBS:
		var h := RIB_FIRST + RIB_PITCH * float(i)
		heights.append_array([[h, -0.75], [h + 0.45, 0.0], [h + RIB_PITCH - 0.5, 0.0]])
	heights.append([RIB_FIRST + RIB_PITCH * RIBS, 0.0])
	var rings: Array = []
	for row: Array in heights:
		rings.append(_grip_ring(float(row[0]), float(row[1]), N))
	# The last two are the head's edge and its face, on the slope.
	for edge: Array in [[2.6, 0.0], [0.7, 0.7], [0.0, 2.4]]:
		var ring := _grip_ring(101.0, 0.0, N)
		for i in N:
			var p: Vector3 = ring[i]
			var flat := Vector2(p.x, p.z)
			flat *= 1.0 - float(edge[1]) / flat.length()
			ring[i] = Vector3(flat.x, DECK + HEAD - HEAD_SLOPE * flat.y - float(edge[0]), flat.y)
		rings.append(ring)
	for k in rings.size() - 1:
		var r0: PackedVector3Array = rings[k]
		var r1: PackedVector3Array = rings[k + 1]
		for i in N:
			var j := (i + 1) % N
			var out := Vector3(r0[i].x + r0[j].x, 0.0, r0[i].z + r0[j].z).normalized()
			var ni := _ring_normal(r0, r1, i)
			var nj := _ring_normal(r0, r1, j)
			var flat_n := out + (ni + nj) * 0.5
			var mi := ni
			var mj := nj
			# The palm's side has no ribs: smooth from ring to ring.
			if k < rings.size() - 4 and sin(TAU * (float(i) + 0.5) / N) > 0.35:
				ni = _palm_normal(rings, k, i)
				nj = _palm_normal(rings, k, j)
				mi = _palm_normal(rings, k + 1, i)
				mj = _palm_normal(rings, k + 1, j)
			b.tri(paint, r0[i], r1[i], r1[j], ni, mi, mj, flat_n)
			b.tri(paint, r0[i], r1[j], r0[j], ni, mj, nj, flat_n)
	var face: PackedVector3Array = rings[rings.size() - 1]
	var n := Vector3(0.0, 1.0, HEAD_SLOPE).normalized()
	for i in N:
		b.tri(paint, Vector3(0.0, DECK + HEAD, 0.0), face[i], face[(i + 1) % N], n, n, n, n)


## The palm side's slope at ring `k`, taken over the rings about it.
static func _palm_normal(rings: Array, k: int, i: int) -> Vector3:
	return _ring_normal(rings[clampi(k - 5, 2, rings.size() - 6)], rings[clampi(k + 5, 3, rings.size() - 4)], i)


## The slope of the band between two rings at point `i`, facing out.
static func _ring_normal(r0: PackedVector3Array, r1: PackedVector3Array, i: int) -> Vector3:
	var n := r0.size()
	var n3 := (r0[(i + 1) % n] - r0[(i - 1 + n) % n]).cross(r1[i] - r0[i]).normalized()
	return -n3 if n3.dot(Vector3(r0[i].x, 0.0, r0[i].z)) < 0.0 else n3


## One ring of the grip `h` over the deck; `push` moves its cord side and flanks, not the palm's.
static func _grip_ring(h: float, push: float, n: int) -> PackedVector3Array:
	var at: Array = GRIP_RINGS[0]
	for k in GRIP_RINGS.size() - 1:
		var a: Array = GRIP_RINGS[k]
		var c: Array = GRIP_RINGS[k + 1]
		if h >= float(a[0]):
			var t := clampf((h - float(a[0])) / (float(c[0]) - float(a[0])), 0.0, 1.0)
			at = [h, lerpf(a[1], c[1], t), lerpf(a[2], c[2], t), lerpf(a[3], c[3], t)]
	var out := PackedVector3Array()
	for i in n:
		var th := TAU * float(i) / n
		var c := cos(th)
		var s := sin(th)
		var deep := push if s < 0.35 or h < 16.0 else 0.0
		var z := (float(at[3]) if s > 0.0 else float(at[2])) + deep
		out.append(Vector3(signf(c) * pow(absf(c), 2.0 / 2.6) * (float(at[1]) + deep), DECK + h, signf(s) * pow(absf(s), 2.0 / 2.6) * z))
	return out
