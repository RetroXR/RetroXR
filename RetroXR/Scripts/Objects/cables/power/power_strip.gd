class_name PowerStrip
extends Node3D

## A power strip: a body the player carries, sockets on top of it, and a captive
## 3 ft cord ending in a wall plug. The scene is the six-outlet US one (NEMA
## 5-15R, grounded); in another mains region it becomes the strip sold there --
## its own body, its count of that region's sockets, its plug (MainsRegions).
##
## Shaped like the Antenna — a lead with a body on one END — but a mains lead, so it
## speaks PowerCord's persistence API (plug_at / seating / restore_*) rather than
## CompositeCable's. Not a PowerCord subclass: that resolves $AppliancePlug in an
## @onready, and this lead's appliance end is the strip itself.
##
## Nothing stops the strip's own plug going into one of its own sockets. Nothing
## should: that is what a real one lets you do too.

## PowerCord's numbering, so a save's "end" means the same thing for both.
const END_WALL := PowerCord.End.WALL

## Every strip in the tree, so a change of mains region reaches them.
const GROUP := "power_strip"

## A region's body is baked as a wall plate (+Z up out of it, MainsRegions.
## strip_sockets' frame), so it is turned to lie on the floor: plate X along the
## strip, plate Y toward -Z, plate Z up.
const PLATE_AT := Transform3D(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0),
	Vector3.ZERO)

const PORT_SCENE := preload("res://Scenes/Objects/cables/power_port.tscn")

## The master switch: a lit rocker on top at the cord end, long side across the strip,
## its +Z half (the body's) in for ON. Its sockets are live only with it ON, and its cap
## glows only while it is ON with power at the strip's plug. The US body's GLB draws it
## (`Switch`, make_power_strip.py, modelled ON); a region's body draws it as its one
## emissive surface in the "switch" room MainsRegions leaves; a body with neither (Japan,
## the UK, Australia, Switzerland) has no switch and always passes power.
const ROCKER_THROW_DEG := 8.0

@onready var _body: RigidBody3D = $Body
@onready var _attach: Node3D = get_node(_anchor_path())
@onready var rope: VerletRope = $VerletRope
@onready var wall_plug: PowerPlug = $WallPlug

var _reach := 0.0
var _rope_built := false

## The region the strip was last made as; "" before _ready.
var region := ""

## The US body as the scene has it, to go back to: each socket's pose, the two
## collision shapes, and where the cord leaves the case.
var _us_sockets := {}
var _us_shapes := {}
var _anchor_home := Transform3D.IDENTITY

## The rocker: one for the strip's life, hung on whatever cap the body has by every region
## change, so its path (Body/RockerFrame/RockerPivot/PowerRocker) is the one a save and
## ObjectSync know. Out of the tree on a body with no switch.
var _rocker: RockerSwitch = null
var _rocker_on := true
var _rocker_mats: Array[StandardMaterial3D] = []
var _rocker_energy: Array[float] = []
var _rocker_lit := false
## A region body's mesh split into [body without the switch, the switch alone or null],
## by mesh path: the switch is one surface of one mesh, and must move on its own.
static var _split := {}


## What the spawn menu puts in the hand that asked for this (its root is not a
## pickable): the strip itself, its cord trailing.
func spawn_hold_target() -> XRToolsPickable:
	return _body


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(MainsPower.CONSUMER_GROUP)
	_rocker = RockerSwitch.new()
	_rocker.name = "PowerRocker"
	_rocker.log_tag = "PowerStrip"
	_rocker.throw_deg = ROCKER_THROW_DEG
	_rocker.engage_radius = 0.012
	_rocker.icon_size = 0.012
	_rocker.collision_layer = 1 | (1 << 20)
	_rocker.toggled.connect(_on_rocker_toggled)
	for s in sockets():
		_us_sockets[s.name] = s.transform
	for path: String in ["CollisionShape3D", "PointerArea/CollisionShape3D"]:
		var shape := _body.get_node(path) as CollisionShape3D
		_us_shapes[path] = [shape.shape, shape.transform]
	_anchor_home = _body.global_transform.affine_inverse() * _attach.global_transform
	set_region(AppPrefs.mains_region)
	wall_plug.cable = self
	# A dangling plug must not shove its own strip across the floor.
	wall_plug.add_collision_exception_with(_body)
	call_deferred("_build_rope")


## One rope, from the switch end of the strip to the plug.
func _build_rope() -> void:
	if not is_inside_tree():
		return
	rope.start_node = _attach
	rope.end_node = wall_plug
	rope.end_anchor_offset = wall_plug.cable_anchor
	rope._init_points()
	_reach = float(rope.segment_count) * rope.segment_length
	_rope_built = true


## Where the cord leaves the body; a subclass with a body of its own names its own.
func _anchor_path() -> NodePath:
	return ^"Body/Shell/PowerStrip/CordAnchor"


## Keep the cord within its reach, moving whichever end is NOT owned — the Antenna's
## rule. A seated plug counts as owned (a snap zone freezes what it holds), so a strip
## plugged into the wall is hauled back toward the outlet when it is let go of.
func _physics_process(_delta: float) -> void:
	if not _rope_built or not is_instance_valid(_body) or not is_instance_valid(wall_plug):
		return
	var from: Vector3 = _attach.global_position
	var to: Vector3 = wall_plug.global_transform * wall_plug.cable_anchor
	if not wall_plug.is_held():
		PlugTether.reel_in(wall_plug, to, from, _reach)
		return
	if _body.freeze:
		return
	var back := CableHaul.haul(_body, from, to, _reach)
	if back != Vector3.ZERO:
		_body.global_position += back


## Make the strip `id`'s: as a strip bought there would be (MainsRegions'
## "strip" entry), its body, its sockets and its own plug. A region whose strip
## names no body keeps the scene's US one with the region's sockets in it. Plugs
## that stop fitting fall out, its own included.
func set_region(id: String) -> void:
	var want := MainsRegions.resolve(id)
	if want == region:
		return
	region = want
	var spec: Dictionary = MainsRegions.of(want).get("strip", {})
	if spec.is_empty():
		spec = MainsRegions.of(MainsRegions.DEFAULT).get("strip", {})
	if spec.has("size"):
		_build_body(want, spec)
	else:
		_us_body(str(spec.get("socket", "nema_5_15_plug")))
	_fit_plug(spec)


## The region's wall plug on the cord: its prongs and its mesh. Out of a socket
## that no longer takes it.
func _fit_plug(spec: Dictionary) -> void:
	wall_plug.set_connector(str(spec.get("plug", wall_plug.connector)))
	var tip := wall_plug.get_node_or_null("PlugTip") as MeshInstance3D
	var mesh_path := str(spec.get("plug_mesh", ""))
	if tip != null and not mesh_path.is_empty():
		tip.mesh = load(mesh_path) as Mesh
		# The cord leaves where this plug's does (a UK plug's out of its bottom).
		wall_plug._derive_cable_anchor()
		if _rope_built:
			rope.end_anchor_offset = wall_plug.cable_anchor
		_fit_plug_boxes(tip.mesh)
	var holder := PowerCord.socket_holding(wall_plug)
	if holder != null and not wall_plug.is_in_group(holder.snap_require):
		holder.drop_object()


## The plug's boxes for the hand and the pointer, round the moulding behind its
## face (the pins are in the wall while it is seated): gen_mains_cords.gd's rule
## for a cord's. Boxes of its own, as the scene's are shared by every strip.
func _fit_plug_boxes(mesh: Mesh) -> void:
	if mesh == null:
		return
	var ab := mesh.get_aabb()
	var size := Vector3(ab.size.x, ab.size.y, -ab.position.z)
	var at := Vector3(ab.get_center().x, ab.get_center().y, ab.position.z * 0.5)
	for pair: Array in [["CollisionShape3D", size],
			["PointerArea/CollisionShape3D", size + Vector3(0.012, 0.012, 0.004)]]:
		var cs := wall_plug.get_node_or_null(str(pair[0])) as CollisionShape3D
		if cs == null:
			continue
		var box := BoxShape3D.new()
		box.size = pair[1]
		cs.shape = box
		cs.position = at


## The region's own body: its mesh, its size for the hand and the pointer, the
## cord out of its switch end, and its sockets where MainsRegions puts them --
## the scene's six first, more made if it has more, the rest shut.
func _build_body(id: String, spec: Dictionary) -> void:
	var size: Vector3 = spec["size"] * 0.001
	(_body.get_node("Shell") as Node3D).visible = false
	var mesh := _body.get_node_or_null("RegionBody") as MeshInstance3D
	if mesh == null:
		mesh = MeshInstance3D.new()
		mesh.name = "RegionBody"
		mesh.transform = PLATE_AT
		_body.add_child(mesh)
	var parts := _split_switch(str(spec["mesh"]))
	mesh.mesh = parts[0]
	var cap: MeshInstance3D = null
	if parts[1] != null:
		cap = MeshInstance3D.new()
		cap.mesh = parts[1]
		cap.transform = PLATE_AT
	_hang_rocker(cap, 0.0)
	# Shapes of its own: the scene's are shared by every strip. The pointer's box stops
	# at the top, so the rocker standing proud of it is what a ray from above meets.
	_set_shape("CollisionShape3D", Vector3(size.x, size.z, size.y), size.z * 0.5)
	_set_shape("PointerArea/CollisionShape3D",
		Vector3(size.x + 0.02, size.z + 0.006, size.y + 0.018), (size.z - 0.006) * 0.5)
	_set_anchor(Transform3D(_anchor_home.basis, Vector3(size.x * 0.5, size.z * 0.5, 0)))
	var layout := MainsRegions.strip_sockets(id)
	var have := sockets()
	for i in layout.size():
		var at: Dictionary = layout[i]
		var s: PowerPort = have[i] if i < have.size() else null
		if s == null:
			s = PORT_SCENE.instantiate() as PowerPort
			s.name = str(at["name"])
			_body.add_child(s)
		s.transform = PLATE_AT * Transform3D(
			Basis.from_euler((at["rotation"] as Vector3) * (PI / 180.0)), at["position"])
		_open(s, str(at["connector"]), true)
	for i in range(layout.size(), have.size()):
		_open(have[i], have[i].connector, false)


## Back to the scene's US body, its six sockets taking `socket`.
func _us_body(socket: String) -> void:
	(_body.get_node("Shell") as Node3D).visible = true
	var mesh := _body.get_node_or_null("RegionBody")
	if mesh != null:
		_body.remove_child(mesh)
		mesh.queue_free()
	for path: String in _us_shapes:
		var shape := _body.get_node(path) as CollisionShape3D
		shape.shape = _us_shapes[path][0]
		shape.transform = _us_shapes[path][1]
	_set_anchor(_anchor_home)
	_hang_rocker(_us_switch_cap(), ROCKER_THROW_DEG)
	for s in sockets():
		if _us_sockets.has(s.name):
			s.transform = _us_sockets[s.name]
			_open(s, socket, true)
		else:
			# One a bigger strip made: out of the tree now, so a later one can
			# take its name again.
			if s.picked_up_object != null:
				s.drop_object()
			_body.remove_child(s)
			s.queue_free()


## A socket taking `connector`, or shut and hidden, letting go of what it holds.
func _open(s: PowerPort, connector: String, used: bool) -> void:
	s.set_connector(connector)
	if not used and s.picked_up_object != null:
		s.drop_object()
	s.enabled = used
	s.visible = used


func _set_shape(path: String, extents: Vector3, y: float) -> void:
	var node := _body.get_node(path) as CollisionShape3D
	var box := BoxShape3D.new()
	box.size = extents
	node.shape = box
	node.transform = Transform3D(Basis.IDENTITY, Vector3(0, y, 0))


## The cord's start, `t` in the body's frame.
func _set_anchor(t: Transform3D) -> void:
	_attach.global_transform = _body.global_transform * t


## Remake every strip in `tree` as `id`'s. Before WallOutlet.apply_region, so a
## strip's plug left in the wall is already the new region's when the plate asks
## whether it still fits.
static func apply_region(tree: SceneTree, id: String) -> void:
	for node in tree.get_nodes_in_group(GROUP):
		(node as PowerStrip).set_region(id)


func on_plug_seating_changed() -> void:
	# Told to the other players, one event per end that moved (MainsSync).
	MainsSync.report(self)


## A peer's seat of one of this lead's ends (EV_RCA_PLUG), and its pull.
func net_seat_plug(end: int, _cord: int, device: Node3D, port_name: String) -> void:
	MainsSync.seat(plug_at(end), device, port_name)


func net_release_plug(end: int, _cord: int) -> void:
	MainsSync.release(plug_at(end))


## Power at one of the strip's sockets: there while its own plug is in a live socket,
## and never through one of its own sockets (MainsPower's walk stops at the loop).
func mains_live_at(at: Node, seen: Dictionary) -> bool:
	var port := at as PowerPort
	if port == null or not port.enabled or port.get_parent() != _body:
		return false
	if not switched_on():
		return false
	return MainsPower.seated_live(wall_plug, seen)


func mains_noun() -> String:
	return "power strip"


func mains_wall_plug() -> Node3D:
	return wall_plug


## The sockets, in order along the strip, shut ones too (Port.enabled).
func sockets() -> Array[PowerPort]:
	var out: Array[PowerPort] = []
	for n in _body.get_children():
		if n is PowerPort:
			out.append(n as PowerPort)
	return out


## Unseat everything this strip touches, then free it: its own plug from whatever
## holds it, and every other plug out of its six sockets. A socket freed while it
## holds someone else's plug leaves that cord pointing at a dead pickable.
func drop_and_free() -> void:
	var port := PowerCord.socket_holding(wall_plug)
	if port != null:
		port.drop_object()
	for s in sockets():
		if s.picked_up_object != null:
			s.drop_object()
	queue_free()


# ── Persistence: PowerCord's API, one end ────────────────────────────────────────

func cord_count() -> int:
	return 1


func plug_at(end: int) -> PowerPlug:
	return wall_plug if end == END_WALL else null


func seating() -> Array[Dictionary]:
	var socket := PowerCord.socket_holding(wall_plug)
	return [{
		"plug": wall_plug,
		"end": int(END_WALL),
		"cord": 0,
		"device": socket.get_device() if socket != null else null,
		"port": String(socket.name) if socket != null else "",
	}]


func restore_plug_poses(seats: Array) -> void:
	for seat: Dictionary in seats:
		if int(seat.get("end", 0)) != END_WALL:
			continue
		var pos: Array = seat.get("position", [])
		var rot: Array = seat.get("rotation", [])
		if pos.size() == 3:
			wall_plug.global_position = Vector3(pos[0], pos[1], pos[2])
		if rot.size() == 3:
			wall_plug.global_rotation_degrees = Vector3(rot[0], rot[1], rot[2])


## Deferred for PowerCord's reason, and because the socket may be one of this strip's
## OWN, which restore_carried_body has only just moved.
func restore_seating(seats: Array) -> void:
	call_deferred("_apply_seating", seats)


func _apply_seating(seats: Array) -> void:
	restore_plug_poses(seats)
	for seat: Dictionary in seats:
		var device: Node3D = seat.get("device")
		var port_name := str(seat.get("port", ""))
		if int(seat.get("end", 0)) != END_WALL or device == null \
				or not is_instance_valid(device) or port_name.is_empty():
			continue
		var port := CompositeCable.port_named(device, port_name)
		if port != null and wall_plug.is_in_group(port.snap_require):
			port.pick_up_object(wall_plug)


## The strip's pose: the root never moves, the player carries the Body — see
## Antenna.carried_body_pose.
func carried_body_pose() -> Dictionary:
	if not is_instance_valid(_body):
		return {}
	var p := _body.global_position
	var r := _body.global_rotation_degrees
	return {"position": [p.x, p.y, p.z], "rotation": [r.x, r.y, r.z]}


func restore_carried_body(data: Dictionary) -> void:
	if not is_instance_valid(_body) or data.is_empty():
		return
	var pos: Array = data.get("position", [])
	var rot: Array = data.get("rotation", [])
	if pos.size() == 3:
		_body.global_position = Vector3(pos[0], pos[1], pos[2])
	if rot.size() == 3:
		_body.global_rotation_degrees = Vector3(rot[0], rot[1], rot[2])
	call_deferred("_build_rope")


# ── The master switch ─────────────────────────────────────────────────────────────

## Whether the strip passes power: its rocker is ON, or it has none.
func switched_on() -> bool:
	return not has_switch() or _rocker.is_on()


## Its menu's Switches section: the master switch, where the body has one.
func menu_switches() -> Array:
	if not has_switch():
		return []
	return [{"label": "Switch", "switch": _rocker, "hint": "Off: every socket on the strip is dead."}]


func has_switch() -> bool:
	return _rocker != null and _rocker.is_inside_tree() and _rocker.target != null


func rocker() -> RockerSwitch:
	return _rocker if has_switch() else null


## A copy of the US GLB's `Switch` as the rocker's cap (the original hidden): a copy, so a
## region change can free the cap with its pivot and leave the model whole.
func _us_switch_cap() -> MeshInstance3D:
	var drawn := _body.get_node("Shell").find_child("Switch", true, false) as MeshInstance3D
	if drawn == null:
		push_warning("[PowerStrip] %s: the US body has no Switch; no rocker" % name)
		return null
	drawn.visible = false
	var cap := MeshInstance3D.new()
	cap.mesh = drawn.mesh
	for i in drawn.mesh.get_surface_count():
		cap.set_surface_override_material(i, drawn.get_active_material(i))
	cap.transform = RockerSwitch._in_frame_of(_body, drawn)
	return cap


## A region's body mesh and its switch apart: the switch is its one emissive surface.
static func _split_switch(path: String) -> Array:
	if _split.has(path):
		return _split[path]
	var whole := load(path) as ArrayMesh
	var body := ArrayMesh.new()
	var cap := ArrayMesh.new()
	for i in whole.get_surface_count():
		var mat := whole.surface_get_material(i)
		var lit := mat is BaseMaterial3D and (mat as BaseMaterial3D).emission_enabled
		var into := cap if lit else body
		into.add_surface_from_arrays(whole.surface_get_primitive_type(i), whole.surface_get_arrays(i))
		into.surface_set_material(into.get_surface_count() - 1, mat)
	var out := [body, cap if cap.get_surface_count() > 0 else null]
	if out[1] == null:
		out[0] = whole
	_split[path] = out
	return out


## Hang the rocker on `cap` (in the body's frame, not yet in the tree; null for a body with
## no switch), `drawn_deg` the angle the cap is drawn at. Its old cap and pivot go; whether
## it is ON stays.
func _hang_rocker(cap: MeshInstance3D, drawn_deg: float) -> void:
	if has_switch():
		_rocker_on = _rocker.is_on()
	if _rocker.get_parent() != null:
		_rocker.get_parent().remove_child(_rocker)
	_rocker.target = null
	var old := _body.get_node_or_null("RockerFrame")
	if old != null:
		_body.remove_child(old)
		old.queue_free()
	_rocker_mats.clear()
	_rocker_energy.clear()
	_rocker_lit = false
	if cap == null:
		print("[PowerStrip] %s: no switch on this body; its sockets always pass power" % name)
		MainsPower.changed(get_tree())
		return
	cap.name = "RockerCap"
	_body.add_child(cap)
	_rocker.adopt_cap(_body, cap, Vector3.UP, Vector3.BACK, null, drawn_deg, true, "RockerFrame", "RockerPivot")
	_rocker.set_on(_rocker_on, false)
	# Its own lamp: every surface's material copied, dark until lit.
	for i in cap.mesh.get_surface_count():
		var src := cap.get_active_material(i) as StandardMaterial3D
		if src == null:
			continue
		var m := src.duplicate() as StandardMaterial3D
		cap.set_surface_override_material(i, m)
		_rocker_mats.append(m)
		_rocker_energy.append(m.emission_energy_multiplier if m.emission_enabled else 0.0)
	_update_lamp(true)
	MainsPower.changed(get_tree())


func _on_rocker_toggled(on: bool) -> void:
	_rocker_on = on
	print("[PowerStrip] %s: switched %s" % [name, "ON" if on else "OFF"])
	_update_lamp()
	# Every device on the strip re-asks.
	MainsPower.changed(get_tree())


## MainsPower: the supply moved somewhere in the room.
func on_mains_changed() -> void:
	_update_lamp()


## The cap glows while the switch is ON with power at the strip's plug.
func _update_lamp(force := false) -> void:
	if _rocker_mats.is_empty() or not is_inside_tree():
		return
	var lit := has_switch() and _rocker.is_on() and MainsPower.seated_live(wall_plug, {})
	if lit == _rocker_lit and not force:
		return
	_rocker_lit = lit
	for i in _rocker_mats.size():
		_rocker_mats[i].emission_energy_multiplier = _rocker_energy[i] if lit else 0.0


func _notification(what: int) -> void:
	# A rocker parked out of the tree (a body with no switch) is freed with the strip.
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_rocker) and not _rocker.is_inside_tree():
		_rocker.free()
