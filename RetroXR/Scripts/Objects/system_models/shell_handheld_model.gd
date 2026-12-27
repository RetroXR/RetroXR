## RetroSystemModelShellHandheld -- a handheld whose whole behavior is read off its shell's own nodes.
##
## The shell is either the one the game builds (UnitBody, a HandheldShellBody) or a mod's GLB with the same node names, so the
## screen, keys, power switch, thumbwheels, covers, cells, jacks and cartridge seat are wired once, here. A subclass gives the
## numbers the nodes cannot say: spec(). The Watara Supervision (RetroSystemModelSupervision) and the Mega Duck
## (RetroSystemModelMegaDuck) are both this.
##
## A shell's frame: millimeters times 0.001, +X the player's right, +Y the top edge, +Z out of the screen. It is laid on its
## back, the middle of its bounds on this node. Every "<name>Pivot" is not turned; the mesh is at its origin.
##
## spec(), all lengths in mm in the shell's own frame unless said:
##   body           UnitBody kind the game builds when there is no Shell yet
##   presses        [mesh, joypad bit, travel] per key
##   dpad           the rocker's mesh ("" for none)
##   panel          the unlit LCD's color
##   picture        [width, height] of the LCD's picture; none: the whole of Screen
##   power          {way: +1/-1 the X the switch slides toward ON, travel, out: how far its touch box stands out, on: modeled ON}
##   volume, contrast   [wheel's mesh, +1/-1 the side its rim is on, radius]
##   cart           [cartridge's length edge to middle, middle's height over the board], opens: the bay's lowest showing point (Y)
##   covers         {cover mesh: [socket id, way out]}
##   jacks          {marker: way out}
##   pieces, pointer    collision: [mesh it goes with, outline (xy), z0, z1] each
##   cable          [mesh, point, way out]: the video lead
##   grip           [half width, y]
class_name RetroSystemModelShellHandheld
extends RetroSystemModelHandheld

const MM := 0.001
const EASE := 0.35
const PIECE_MARGIN := 0.0005
const POINTER_GROWTH := 0.0003
const TILT := 0.09
const CONTRAST_FADE := 0.75
const CONTRAST_DARK := 0.5
const PANEL_PALE := Color(0.72, 0.75, 0.70)

var _spec: Dictionary = {}
var _presses: Array = []            # [node, rest, joypad bit, travel]
var _dpad: Node3D = null
var _dpad_rest: Variant = null
var _wheels: Array = []             # [VRKnob, wheel, rest, value shown]
var _contrast_knob: VRKnob = null
var _contrast_film: StandardMaterial3D = null
var _contrast_shown := NAN
var _lamps: Array = []              # [MeshInstance3D, surface, lit material]
var _cart_slot: XRToolsSnapZone = null
var _movable: Array = []            # [CollisionShape3D, its body, the node it goes with]


## The numbers above, a subclass's.
func spec() -> Dictionary:
	return {}


## The shell: what the game builds. A mod's model gives its own scene instead.
func _make_shell() -> Node3D:
	return UnitBody.instantiate(str(_spec.get("body", "")))


func _ready() -> void:
	_spec = spec()
	if get_node_or_null("Shell") == null:
		var shell := _make_shell()
		if shell == null:
			push_error("[ShellHandheld] %s: no shell" % name)
		else:
			shell.name = "Shell"
			add_child(shell)
	_lay_down()
	super()


## On its back, the middle of what is drawn on this node.
func _lay_down() -> void:
	var shell := get_node_or_null("Shell") as Node3D
	if shell == null:
		return
	shell.transform = Transform3D.IDENTITY
	var box := _glb_local_aabb(shell)
	var down := Basis(Vector3.RIGHT, -PI * 0.5)
	shell.transform = Transform3D(down, -(down * box.get_center()))


func _part(node_name: String) -> Node3D:
	return _glb.find_child(node_name, true, false) as Node3D if _glb != null else null


## Where a shell node is, in this node's own frame.
func _pose_of(node: Node3D) -> Transform3D:
	return global_transform.affine_inverse() * node.global_transform


func _on_shell_ready() -> void:
	if _glb == null or _spec.is_empty():
		return
	_build_screen()
	_bind_keys()
	_build_power_switch()
	_volume_knob = _build_wheel("VolumeSlider", _spec["volume"], 0.75)
	_contrast_knob = _build_wheel("ContrastSlider", _spec["contrast"], 0.5)
	_find_lamps()
	for marker: String in _spec.get("jacks", {}):
		var at := _part(marker)
		if at != null:
			at.set_meta(&"out", _spec["jacks"][marker])
	if CoverSlots.host_of(self) != null:
		_build_covers()
		CellSlots.build_seats(_glb)


# ── the picture ──

## The game's own quad on the shell's screen, going where the screen goes. Where the real LCD's picture does not fill the
## window, the shell's screen stays round it as the panel's margin.
func _build_screen() -> void:
	var lcd := _part("Screen") as MeshInstance3D
	if lcd == null:
		return
	var box := lcd.get_aabb()
	var size := Vector2(box.size.x, box.size.y)
	var picture: Array = _spec.get("picture", [])
	var lift := 0.0
	if not picture.is_empty():
		size = Vector2(picture[0], picture[1]) * MM
		lift = 0.0001
	else:
		lcd.visible = false
	var quad := QuadMesh.new()
	quad.size = size
	_screen = MeshInstance3D.new()
	_screen.name = "HandheldScreen"
	_screen.mesh = quad
	# The unlit panel's own color; a shell's screen is a plain surface for the picture.
	var panel := StandardMaterial3D.new()
	panel.albedo_color = _spec.get("panel", Color8(104, 116, 44))
	panel.roughness = 0.3
	_screen_off_material = panel
	lcd.set_surface_override_material(0, panel)
	_screen.set_surface_override_material(0, _screen_off_material)
	lcd.get_parent().add_child(_screen)
	var middle := box.get_center()
	_screen.transform = lcd.transform.translated_local(Vector3(middle.x, middle.y, box.end.z + lift))
	screen_size = size


# ── the controls ──

func _bind_keys() -> void:
	for row: Array in _spec.get("presses", []):
		var node := _part(row[0])
		if node != null:
			_presses.append([node, node.transform, int(row[1]), float(row[2]) * MM])
	_dpad = _part(str(_spec.get("dpad", ""))) if not str(_spec.get("dpad", "")).is_empty() else null
	if _dpad != null:
		_dpad_rest = _dpad.transform


## Every transform here is in the control meshes' parent frame, their pivot's: +Z out of the face.
func animate_controls(btn: int, _lstick: Vector2, _rstick: Vector2) -> void:
	for e: Array in _presses:
		var rest: Transform3D = e[1]
		_ease_to(e[0], rest.translated(Vector3(0, 0, -float(e[3]) if (btn >> int(e[2])) & 1 else 0.0)))
	if _dpad != null:
		var up := float((btn >> ControllerBindings.JOYPAD_UP) & 1) - float((btn >> ControllerBindings.JOYPAD_DOWN) & 1)
		var right := float((btn >> ControllerBindings.JOYPAD_RIGHT) & 1) - float((btn >> ControllerBindings.JOYPAD_LEFT) & 1)
		var rest: Transform3D = _dpad_rest
		_ease_to(_dpad, Transform3D(Basis(Vector3.RIGHT, -up * TILT) * Basis(Vector3.UP, right * TILT) * rest.basis, rest.origin))


func _ease_to(node: Node3D, target: Transform3D) -> void:
	node.transform = node.transform.interpolate_with(target, EASE)


static func _touch_box(size: Vector3) -> CollisionShape3D:
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	col.shape = BoxShape3D.new()
	(col.shape as BoxShape3D).size = size
	return col


## The slide in the top edge. Its frame: X the way to ON, Y out of the shell; its origin mid-travel.
func _build_power_switch() -> void:
	var pivot := _part("PowerSwitchPivot")
	if pivot == null:
		return
	var p: Dictionary = _spec["power"]
	var travel := float(p["travel"]) * MM
	var modeled := 1.0 if bool(p.get("on", false)) else 0.0
	var slider := VRSlider.new()
	slider.name = "PowerSwitch"
	slider.travel = travel
	slider.steps = 2
	slider.engage_radius = 0.025
	slider.value = modeled
	slider.collision_layer = 1048577
	var none := MeshInstance3D.new()
	none.name = "KnobMesh"
	none.visible = false
	slider.add_child(none)
	var col := _touch_box(Vector3(0.012, 0.01, 0.01))
	col.position = Vector3(0.0, float(p.get("out", 3.0)) * MM, 0.0)
	slider.add_child(col)
	var way := float(p["way"])
	pivot.get_parent().add_child(slider)
	slider.transform = Transform3D(Basis(Vector3(way, 0, 0), Vector3.UP, Vector3(0, 0, way)), pivot.position)
	slider.translate_object_local(Vector3((0.5 - modeled) * travel, 0, 0))
	slider.add_to_group(POWER_SWITCH_GROUP)
	_power_switch = slider
	_adopt_knob(slider, "PowerSwitch")
	# "PowerSwitch" is the cap's name and the slider's: the cap is the mesh.
	var cap := pivot.get_node_or_null("PowerSwitch") as MeshInstance3D
	if cap != null:
		slider.set_knob_mesh(cap)
	slider.set_value_no_signal(0.0)


## A thumbwheel: the game's knob on its axle (the pivot's Z), its touch box over the rim where it shows in the case's side.
func _build_wheel(knob_name: String, row: Array, start: float) -> VRKnob:
	var wheel := _part(row[0])
	if wheel == null:
		return null
	var pivot := wheel.get_parent() as Node3D
	var knob := VRKnob.new()
	knob.name = knob_name
	knob.deg_at_zero = 135.0
	knob.deg_at_one = -135.0
	knob.engage_radius = 0.02
	knob.rim_drag = true
	knob.rim_travel = 0.03
	knob.haptics = true
	knob.detents = 16
	knob.center_magnitude = 0.45 if start == 0.5 else 0.0
	knob.value = start
	knob.collision_layer = 1048577
	var turn := Node3D.new()
	turn.name = VRKnob.PIVOT_NAME
	knob.add_child(turn)
	var col := _touch_box(Vector3(0.008, 0.014, 0.007))
	col.position = Vector3(float(row[1]) * float(row[2]) * MM, 0, 0)
	knob.add_child(col)
	pivot.get_parent().add_child(knob)
	knob.transform = pivot.transform
	_wheels.append([knob, wheel, wheel.transform, NAN])
	return knob


## Each wheel follows its knob's VALUE, so one set without a signal (a restore, a peer's wheel) turns it too.
func _turn_wheels() -> void:
	for e: Array in _wheels:
		var knob: VRKnob = e[0]
		if knob.value == e[3]:
			continue
		e[3] = knob.value
		var rest: Transform3D = e[2]
		(e[1] as Node3D).transform = Transform3D(
			Basis(Vector3.BACK, deg_to_rad(lerpf(knob.deg_at_zero, knob.deg_at_one, knob.value))) * rest.basis, rest.origin)
	if _contrast_knob != null and _contrast_knob.value != _contrast_shown:
		_contrast_shown = _contrast_knob.value
		_paint_contrast(_contrast_shown)


## CONTRAST: a film over the picture, lit by the room as the panel is, since no core has the control. In the middle there is
## none; toward 0 the picture fades into the panel, toward 1 the panel darkens. Which way a real wheel runs is not known.
func _paint_contrast(v: float) -> void:
	if _screen == null:
		return
	var color := Color(0, 0, 0, 0)
	if v < 0.5:
		color = Color(PANEL_PALE, (0.5 - v) * 2.0 * CONTRAST_FADE)
	elif v > 0.5:
		color = Color(0, 0, 0, (v - 0.5) * 2.0 * CONTRAST_DARK)
	if color.a <= 0.001:
		_screen.material_overlay = null
		return
	if _contrast_film == null:
		_contrast_film = StandardMaterial3D.new()
		_contrast_film.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_contrast_film.roughness = 0.35
	_contrast_film.albedo_color = color
	_screen.material_overlay = _contrast_film


func menu_rows() -> Array:
	if _contrast_knob == null:
		return []
	return [{"id": "contrast", "label": "Contrast", "value": _contrast_knob.value}]


func set_menu_row(id: String, value: Variant) -> void:
	if id == "contrast" and _contrast_knob != null:
		_contrast_knob.set_value(clampf(float(value), 0.0, 1.0))


func _process(delta: float) -> void:
	super(delta)
	_turn_wheels()


# ── the lamp ──

## The surfaces whose material is named "..._Lamp": lit while the machine runs.
func _find_lamps() -> void:
	for n in _glb.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s in (mi.mesh.get_surface_count() if mi.mesh != null else 0):
			var mat := mi.get_active_material(s) as StandardMaterial3D
			if mat == null or not str(mat.resource_name).ends_with("_Lamp"):
				continue
			var lit := mat.duplicate() as StandardMaterial3D
			lit.albedo_color = Color(0.95, 0.12, 0.08)
			lit.emission_enabled = true
			lit.emission = Color(1.0, 0.12, 0.06)
			lit.emission_energy_multiplier = 2.0
			_lamps.append([mi, s, lit, mi.get_surface_override_material(s)])


func _light_lamps(on: bool) -> void:
	for e: Array in _lamps:
		(e[0] as MeshInstance3D).set_surface_override_material(int(e[1]), e[2] if on else e[3])


func on_power_on() -> void:
	super()
	_light_lamps(true)


func on_power_off() -> void:
	super()
	_light_lamps(false)


# ── covers, cells and jacks ──

func _build_covers() -> void:
	var covers: Dictionary = _spec.get("covers", {})
	for part_name: String in covers:
		var part := _part(part_name) as MeshInstance3D
		if part == null:
			continue
		var paint := part.get_active_material(0)
		var zone := CoverSlots.shell_cover(part, str(covers[part_name][0]), covers[part_name][1])
		if zone == null or paint == null:
			continue
		# In its case's color wherever it is; a mod dresses it in its own (the "PortCover" hook).
		var put_on := func(cover: Node3D) -> void:
			var mesh := cover.get_node_or_null("Mesh") as MeshInstance3D
			if mesh != null and mesh.material_override == null and mesh.mesh is BoxMesh:
				mesh.material_override = paint
		zone.has_picked_up.connect(put_on)
		if zone.picked_up_object != null:
			put_on.call(zone.picked_up_object)


func headphone_jack() -> Dictionary:
	var mouth := _part("PhonesPort")
	if mouth == null:
		return {}
	var at := _pose_of(mouth)
	return {"position": at.origin, "normal": (at.basis * Vector3.DOWN).normalized()}


func configure_cable_attach(attach_point: Node3D) -> void:
	super(attach_point)
	var row: Array = _spec.get("cable", [])
	var on := _part(row[0]) if not row.is_empty() else null
	if on == null:
		return
	var at := _pose_of(on)
	attach_point.position = at * ((row[1] as Vector3) * MM)
	aim_cable_exit(attach_point, (at.basis * (row[2] as Vector3)).normalized())


func get_grip_anchor(is_left: bool) -> Transform3D:
	var row: Array = _spec.get("grip", [])
	if row.is_empty() or _glb == null:
		return super(is_left)
	var x := float(row[0]) * MM
	var at := _glb.transform * Vector3(-x if is_left else x, float(row[1]) * MM, 0.0)
	return Transform3D(Basis(), at)


# ── the cartridge ──

## CartAnchor is where the cartridge's board edge comes to rest, turned so its label faces the case; the slot takes one by its
## middle. The label ends up on the back, as in the real machine.
func configure_cartridge_slot(slot: Node3D) -> void:
	super(slot)
	_cart_slot = slot as XRToolsSnapZone
	_seat_slot()
	var grab_col := slot.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if grab_col != null:
		grab_col.position = Vector3(0.0, cart_size.y * 0.5, 0.0)


func _seat_slot() -> void:
	var anchor := _part("CartAnchor")
	if anchor == null or not is_instance_valid(_cart_slot):
		return
	var cart: Array = _spec["cart"]
	_cart_slot.global_transform = anchor.global_transform.orthonormalized() \
		* Transform3D(Basis.IDENTITY, Vector3(0.0, float(cart[0]), float(cart[1])) * MM)


## All of a seated cartridge that shows in the back is there to be taken, not only what stands out of the top.
func play_cartridge_insert(cartridge: Node3D, slot: Node3D) -> void:
	super(cartridge, slot)
	var anchor := _part("CartAnchor")
	if anchor == null or not cartridge.has_method("set_seated_grab_stub"):
		return
	var top := anchor.position.y + float(_spec["cart"][0]) * MM + cart_size.y * 0.5
	cartridge.call("set_seated_grab_stub", maxf(top - float(_spec["opens"]) * MM, 0.012))
	# Its pointer target as thick as its body, or the console's lent copy of the body answers first.
	var col := cartridge.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var pcol := cartridge.get_node_or_null("PointerArea/CollisionShape3D") as CollisionShape3D
	if col != null and pcol != null and col.shape is BoxShape3D and pcol.shape is BoxShape3D:
		var shape := pcol.shape.duplicate() as BoxShape3D
		shape.size.z = maxf(shape.size.z, (col.shape as BoxShape3D).size.z)
		pcol.shape = shape


# ── the body ──

func configure_handheld_body(host: Node3D) -> void:
	super(host)
	if _glb == null or _spec.is_empty():
		return
	_movable.clear()
	_fit_pieces(host, _spec["pieces"], 0.0)
	var area := host.get_node_or_null("PointerArea") as Node3D
	if area != null:
		_fit_pieces(area, _spec["pointer"], POINTER_GROWTH / MM)
	if host is RigidBody3D:     # Jolt drops contacts of a many-shaped body that reports none
		(host as RigidBody3D).max_contacts_reported = maxi((host as RigidBody3D).max_contacts_reported, 1)


func _fit_pieces(body: Node3D, pieces: Array, grow: float) -> void:
	var first := body.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if first == null:
		return
	for i in pieces.size():
		var piece: Array = pieces[i]
		var on := _part(piece[0])
		if on == null:
			continue
		var outline: PackedVector2Array = piece[1]
		if grow > 0.0:
			outline = Geometry2D.offset_polygon(outline, grow, Geometry2D.JOIN_MITER)[0]
		var points := PackedVector3Array()
		for p in outline:
			points.append(Vector3(p.x, p.y, float(piece[2]) - grow) * MM)
			points.append(Vector3(p.x, p.y, float(piece[3]) + grow) * MM)
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		shape.margin = PIECE_MARGIN
		var col := first
		if i > 0:
			col = CollisionShape3D.new()
			col.name = "ShellPiece%d" % i
			body.add_child(col)
		col.shape = shape
		_movable.append([col, body, on])
	_follow_parts()


## The collision of a part that turned, put back on it.
func _follow_parts() -> void:
	for e: Array in _movable:
		if is_instance_valid(e[0]) and is_instance_valid(e[1]):
			(e[0] as Node3D).transform = (e[1] as Node3D).global_transform.affine_inverse() * (e[2] as Node3D).global_transform


## After a part of the case has turned: collision, the cartridge's seat and the DC jack go with it.
func _case_moved() -> void:
	_follow_parts()
	_seat_slot()
	var host := CoverSlots.host_of(self)
	if host == null:
		return
	if is_instance_valid(_cart_slot) and _cart_slot.picked_up_object is CollisionObject3D and host is CollisionObject3D:
		SeatedCollision.lend(host as CollisionObject3D, _cart_slot.picked_up_object as CollisionObject3D, _cart_slot)
	var power: Variant = host.get("_power_ctl")
	if power is SystemPower:
		(power as SystemPower).place_inlet()


## A rectangle of an outline, for the pieces.
static func quad(x0: float, x1: float, y0: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])
