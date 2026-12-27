## RetroSystemModelVectrex -- a primitive GCE Vectrex (1982), at the sizes of RetroXR-models'
## gce/vectrex/console (247.6 x 366.7 x 292 mm) and in its frame: Y up from the table, the screen
## toward +Z. Built in code; nothing is loaded.
##
##   the screen   its own 9-inch upright tube, and its only picture: the machine has no video output
##                (has_no_video_out), so no lead and no television ever show it;
##   the sound    its own speaker, behind the bay (audio_gate, audio_speaker_positions);
##   OFF/VOLUME   one knob, as on the real one: the first of its turn is the switch, the rest the
##                volume. A two-step slider nobody sees holds the switch's state (_power_slider), which is
##                what the menu, a power cut and a save already speak to;
##   RESET        the round button beside it;
##   brightness   the knurled shaft on the back;
##   the bay      two DE-9 ports, the 1st player's on the right, and the place the control panel folds
##                into (PAD_ZONE), held by the catch;
##   the frame    round the tube, where a screen overlay lies (OVERLAY_ZONE);
##   the slot     low in the right side: a cartridge goes in along -X, label up;
##   the mains    a captive cord from under the back (PowerCordExit).
##
## Parts are found by the model's own names (Screen, ResetButton, VolumeKnob, BrightnessShaft, Latch),
## so a mod puts its shell in by overriding _build_case alone. See docs/dev/vectrex.md.
class_name RetroSystemModelVectrex
extends RetroSystemModel

const MM := 0.001
const CASE := Color8(47, 47, 48)
const REAR := Color8(40, 40, 42)
const SMOOTH := Color8(36, 36, 38)
const BLACK := Color8(20, 20, 21)
const GLASS := Color8(122, 128, 122)
const INK := Color8(214, 214, 208)

const RESET_AT := Vector3(17.4, 23.7, 54.6)
const RESET_TRAVEL := 2.0
const VOLUME_AT := Vector3(45.1, 24.7, 61.0)
const BRIGHT_AT := Vector3(50.2, 238.8, -157.8)
const LATCH_AT := Vector3(0.3, 83.5, 58.0)
const CART_AT := Vector3(97.7, 50.0, -8.2)
const CORD_AT := Vector3(-24.0, 15.0, -34.4)
const PORT_1 := Vector3(71.9, 49.6, 45.4)
const PORT_2 := Vector3(17.45, 49.95, 45.4)
const SPEAKER_AT := Vector3(-49.0, 46.0, 40.0)
## The overlay's frame: the middle of a sheet's back, leaning back with the hood.
const OVERLAY_AT := Vector3(0.0, 210.2, 80.8736)
const LEAN_DEG := 5.35
## The control panel's hinge line. Folded in it stands on its back edge, its underside to the front.
const HINGE_AT := Vector3(0.0, 24.3, 89.4)

const OVERLAY_ZONE := "VectrexOverlaySeat"
const PAD_ZONE := "VectrexPanelBay"
const PAD_GROUP := "vectrex_control_panel"
## What the panel's hinge point asks its zone for.
const BAY_GROUP := &"vectrex_panel_bay"

## How far the knob turns before it clicks on, of its whole turn.
const CLICK := 0.08
const DEFAULT_VOLUME := 0.6
const LATCH_LIFT_DEG := 14.0

var _knob: VRKnob = null
var _bright: VRKnob = null
var _screen: MeshInstance3D = null
var _screen_off: Material = null
var _shown: Texture2D = null
var _volume := DEFAULT_VOLUME
var _overlay_zone: XRToolsSnapZone = null
var _pad_zone: XRToolsSnapZone = null
var _latch_tween: Tween = null
var _syncing := false


func _ready() -> void:
	_build_case()
	_screen = _part("Screen") as MeshInstance3D
	if _screen != null:
		_screen_off = _screen.get_active_material(0)
	_build_power_state()
	_knob = _build_knob("VolumeControl", _part("VolumePivot"), 9.5, 0.0, -270.0)
	if _knob != null:
		_knob.value_changed.connect(_on_knob)
	_bright = _build_knob("BrightnessControl", _part("BrightnessPivot"), 8.0, 0.5, 270.0)
	if _bright != null:
		_bright.value_changed.connect(_on_brightness)
	var cord := Marker3D.new()
	cord.name = "PowerCordExit"
	add_child(cord)
	cord.position = CORD_AT * MM
	print("[Vectrex] built: screen %s, knob %s, reset %s" % [_screen != null, _knob != null, _part("ResetButton") != null])


func _part(part_name: String) -> Node3D:
	return find_child(part_name, true, false) as Node3D


## `node`'s place in this model's frame, turned as the model is.
func _place(node: Node3D) -> Vector3:
	return global_transform.affine_inverse() * node.global_position


# --- what kind of machine it is -----------------------------------------------------

func get_builtin_screen() -> MeshInstance3D:
	return _screen


## Its tube is all it has: RetroSystem gives it no video lead and offers no switch for one.
func has_no_video_out() -> bool:
	return true


func get_controller_port_count() -> int:
	return 2


## The core's info names one port; it reads two.
func port_count_is_fixed() -> bool:
	return true


## The core's own renderer, and not its graphics-card one, which leaves most of the picture out here.
func get_forced_core_options() -> Dictionary:
	return {"vecx_use_hw": "Software"}


func prints_own_name() -> bool:
	return true


func audio_gate() -> Dictionary:
	return {"gated": true, "left": true, "right": true}


func audio_speaker_positions() -> PackedVector3Array:
	return PackedVector3Array([SPEAKER_AT * MM, SPEAKER_AT * MM])


# --- the picture --------------------------------------------------------------------

func _process(_delta: float) -> void:
	var tex := host_picture()
	if tex != _shown:
		_show_picture(tex)


## The core's picture on the tube, whole and upright; its own gray-green glass when there is none.
func _show_picture(tex: Texture2D) -> void:
	_shown = tex
	if _screen == null:
		return
	if tex == null:
		_screen.set_surface_override_material(0, _screen_off)
		return
	var mat := picture_material(tex)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	mat.texture_repeat = false
	mat.roughness = 0.12
	var box := _screen.get_aabb().size
	var fit := (tex.get_size().x / maxf(tex.get_size().y, 1.0)) / (box.x / maxf(box.y, 0.001))
	# The picture is a little wider than the glass: its width fills it, black over and under.
	var tall := maxf(fit, 1.0)
	var wide := maxf(1.0 / maxf(fit, 0.01), 1.0)
	mat.uv1_scale = Vector3(wide, tall, 1.0)
	mat.uv1_offset = Vector3((1.0 - wide) * 0.5, (1.0 - tall) * 0.5, 0.0)
	_apply_brightness()
	_screen.set_surface_override_material(0, mat)


func _on_brightness(_v: float) -> void:
	_apply_brightness()


func _apply_brightness() -> void:
	if _picture_material != null and _bright != null:
		_picture_material.emission_energy_multiplier = lerpf(0.2, 1.8, _bright.value)


# --- the knob: the switch and the volume --------------------------------------------

func _build_power_state() -> void:
	var state := VRSlider.new()
	state.name = "PowerSwitch"
	state.steps = 2
	state.collision_layer = 0
	state.collision_mask = 0
	state.add_to_group(POWER_SWITCH_GROUP)
	state.value = 0.0
	add_child(state)
	state.collision_layer = 0
	state.process_mode = Node.PROCESS_MODE_DISABLED
	state.value_changed.connect(_on_power_slider_changed)
	_power_slider = state


## A knob on the model's own pivot, which turns about its Z by `sweep` degrees from its low end: up is
## clockwise to whoever faces it, so the shaft on the back turns the other way about the same axis.
func _build_knob(control: String, pivot: Node3D, radius: float, at_rest: float, sweep: float) -> VRKnob:
	if pivot == null:
		push_warning("[Vectrex] the model has no pivot for %s" % control)
		return null
	var knob := VRKnob.new()
	knob.name = control
	knob.target = pivot
	knob.deg_at_zero = 0.0
	knob.deg_at_one = sweep
	knob.engage_radius = 0.022
	knob.follow_roll = true
	knob.haptics = true
	knob.detents = 12
	knob.value = at_rest
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(radius * 2.0, radius * 2.0, 14.0) * MM
	col.shape = box
	knob.add_child(col)
	add_child(knob)
	knob.position = _place(pivot)
	return knob


func _on_knob(v: float) -> void:
	if _syncing:
		return
	var on := v > CLICK
	if on:
		_volume = clampf((v - CLICK) / (1.0 - CLICK), 0.0, 1.0)
		_apply_volume()
	# A save puts every knob back as it was; a restored machine is off all the same, so it keeps
	# the volume and the knob goes back past the click.
	if _knob.has_meta(&"net_restore_in_progress"):
		_sync_knob.call_deferred()
		return
	if on != (_power_slider.value > 0.5):
		_power_slider.set_value(1.0 if on else 0.0)
		# Refused (no supply): the switch stays where the hand left it, as a real one does.


func _apply_volume() -> void:
	var host := get_parent()
	if host != null and host.has_method("set_audio_volume"):
		host.set_audio_volume(_volume)


## The knob follows the switch: the menu's Power row, another player, a cut supply that comes back.
func _sync_knob() -> void:
	if _knob == null or not is_instance_valid(_knob):
		return
	var on := _power_slider.value > 0.5
	if on == (_knob.value > CLICK):
		return
	_syncing = true
	_knob.set_value_no_signal(CLICK + (1.0 - CLICK) * maxf(_volume, 0.05) if on else 0.0)
	_syncing = false


func volume_knob() -> VRKnob:
	return _knob


func brightness_knob() -> VRKnob:
	return _bright


func on_power_on() -> void:
	super()
	_apply_volume()
	_sync_knob.call_deferred()


func on_power_off() -> void:
	super()
	_sync_knob.call_deferred()


func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	if power_btn != null:
		power_btn.set_active(false)
	if eject_btn != null:
		eject_btn.set_active(false)
	var cap := _part("ResetButton") as MeshInstance3D
	if reset_btn == null or cap == null:
		return
	for part: String in ["ButtonMesh", "ButtonLabel"]:
		var own := reset_btn.get_node_or_null(part) as Node3D
		if own != null:
			own.hide()
	reset_btn.global_position = cap.global_transform * cap.get_aabb().get_center()
	reset_btn.set_button_mesh(cap)
	reset_btn.trigger_radius = 0.012
	reset_btn.depress_depth = RESET_TRAVEL * MM
	reset_btn.set_depress_axis_world(-global_basis.z)
	reset_btn.fit_box_to_mesh()


# --- the ports, the slot and the bay ------------------------------------------------

## The game's picture lead has no jack here: its drawn plug goes too.
func configure_cable_attach(attach_point: Node3D) -> void:
	var drawn := attach_point.get_node_or_null("PortVisual") as MeshInstance3D
	if drawn != null:
		drawn.hide()


## A zone's +Z out of the bay and its +Y down: a plug seats by a half turn, so it stands wide row up.
func configure_controller_ports(port_zones: Array) -> void:
	var at := [PORT_1, PORT_2]
	for i in mini(port_zones.size(), at.size()):
		(port_zones[i] as Node3D).transform = Transform3D(Basis(Vector3.BACK, PI), (at[i] as Vector3) * MM)
	hide_port_placeholders(port_zones)


## The cartridge's own +Y out of the slot (to the right) and its label up.
func configure_cartridge_slot(slot: Node3D) -> void:
	var lies := Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP)
	var half := MediaDimensions.cart_size("vectrex").y * 0.5
	slot.transform = Transform3D(lies, CART_AT * MM + Vector3(half, 0.0, 0.0))
	var visual := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if visual != null:
		visual.hide()


func get_cartridge_insert_direction() -> Vector3:
	return -global_transform.basis.x.normalized()


func attach_to_host(host: Node3D) -> void:
	_overlay_zone = _seat(host, OVERLAY_ZONE, VectrexOverlay.GROUP, 0.10,
		Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-LEAN_DEG)), OVERLAY_AT * MM))
	_overlay_zone.has_picked_up.connect(func(_what: Node3D) -> void: _dress_overlay())
	_pad_zone = _seat(host, PAD_ZONE, PAD_GROUP, 0.10,
		Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), HINGE_AT * MM))
	_pad_zone.add_to_group(BAY_GROUP)
	SeatedCollision.follow(host as CollisionObject3D, _pad_zone)
	_pad_zone.has_picked_up.connect(func(_what: Node3D) -> void: _click_latch("in"))
	_pad_zone.has_dropped.connect(func() -> void: _click_latch("out"))


## On the machine and not on this model, so a save finds the seat whoever's shell is on.
func _seat(host: Node3D, seat: String, group: String, reach: float, at: Transform3D) -> XRToolsSnapZone:
	var zone := CoverSlots.make_zone(seat, group, reach, host)
	zone.transform = at
	zone.add_to_group(ScenePersistence.MOD_ZONE_GROUP)
	return zone


func overlay_zone() -> XRToolsSnapZone:
	return _overlay_zone


func panel_zone() -> XRToolsSnapZone:
	return _pad_zone


func on_media_inserted(_cartridge: Node) -> void:
	_dress_overlay()


## The overlay on the frame takes the art of the game in the slot, when the player has it.
func _dress_overlay() -> void:
	if _overlay_zone == null or not is_instance_valid(_overlay_zone.picked_up_object):
		return
	var sheet := _overlay_zone.picked_up_object as VectrexOverlay
	var slot := get_parent().get_node_or_null("CartridgeSlot") as XRToolsSnapZone
	if sheet == null or slot == null or not is_instance_valid(slot.picked_up_object):
		return
	sheet.wear(str(slot.picked_up_object.get("rom_path")))


func _click_latch(way: String) -> void:
	var pivot := _part("LatchPivot")
	if pivot == null or not is_inside_tree():
		return
	print("[Vectrex] control panel folded %s" % way)
	if _latch_tween != null:
		_latch_tween.kill()
	_latch_tween = create_tween()
	_latch_tween.tween_property(pivot, "rotation:x", deg_to_rad(-LATCH_LIFT_DEG), 0.06)
	_latch_tween.tween_property(pivot, "rotation:x", 0.0, 0.10)


# --- the body in the room -----------------------------------------------------------

## The case as boxes, with the screen's funnel and the bay left open so a hand or a pointer reaches
## the overlay, the knob, RESET and the ports.
static func body_boxes() -> Array[AABB]:
	var out: Array[AABB] = []
	for b: Array in [
			[-120.0, 0.0, -70.0, 120.0, 366.7, 46.0],
			[-98.0, 6.0, -161.8, 98.0, 320.0, -70.0],
			[-123.8, 312.0, 46.0, 123.8, 360.0, 112.0],
			[-116.0, 91.4, 46.0, 116.0, 108.0, 130.0],
			[-123.8, 91.4, 46.0, -81.0, 312.0, 114.0],
			[81.0, 91.4, 46.0, 123.8, 312.0, 114.0],
			[-81.0, 108.0, 46.0, 81.0, 312.0, 75.0],
			[-117.0, 0.0, 46.0, -100.9, 91.4, 105.9],
			[100.9, 0.0, 46.0, 117.0, 91.4, 105.9]]:
		var lo := Vector3(b[0], b[1], b[2]) * MM
		out.append(AABB(lo, Vector3(b[3], b[4], b[5]) * MM - lo))
	return out


func configure_collision(host: Node3D) -> void:
	var boxes := body_boxes()
	for path: String in ["CollisionShape3D", "PointerArea/CollisionShape3D"]:
		var col := host.get_node_or_null(path) as CollisionShape3D
		if col == null or not (col.shape is BoxShape3D):
			continue
		col.shape = col.shape.duplicate()
		(col.shape as BoxShape3D).size = boxes[0].size
		col.position = boxes[0].get_center()
		var body := col.get_parent()
		if body == null or body.has_node("VectrexShape1"):
			continue
		for i in range(1, boxes.size()):
			var more := CollisionShape3D.new()
			more.name = "VectrexShape%d" % i
			var shape := BoxShape3D.new()
			shape.size = boxes[i].size
			more.shape = shape
			body.add_child(more)
			more.position = boxes[i].get_center()


# --- the stand-in -------------------------------------------------------------------

## The one thing a mod's model overrides: put a shell in with the parts named as here.
func _build_case() -> void:
	var paint := {"case": CASE, "rear": REAR, "smooth": SMOOTH, "black": BLACK, "ink": INK,
		"metal": Color8(176, 172, 160), "core": BLACK}
	var body := ConnectorShapes.mesh_of(_draw_body, paint)
	_mesh(self, "Body", body["mesh"], Vector3.ZERO)
	var glass := ArrayMesh.new()
	glass.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _glass_arrays())
	var off := StandardMaterial3D.new()
	off.albedo_color = GLASS
	off.roughness = 0.12
	off.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.surface_set_material(0, off)
	_mesh(self, "Screen", glass, Vector3.ZERO)
	_moving("ResetPivot", "ResetButton", RESET_AT, func(s: ConnectorShapes.Sink) -> void:
		ConnectorShapes.post(s, "black", Vector2.ZERO, 6.4, -6.0, 0.0, 16), paint)
	_moving("VolumePivot", "VolumeKnob", VOLUME_AT, func(s: ConnectorShapes.Sink) -> void:
		ConnectorShapes.post(s, "black", Vector2.ZERO, 5.5, -13.0, 0.0, 16)
		ConnectorShapes.box(s, "ink", Vector3(-0.5, 1.6, -0.2), Vector3(0.5, 5.3, 0.15), ["-z"]), paint)
	_moving("BrightnessPivot", "BrightnessShaft", BRIGHT_AT, func(s: ConnectorShapes.Sink) -> void:
		ConnectorShapes.post(s, "black", Vector2.ZERO, 3.6, 10.0, 0.0, 12)
		ConnectorShapes.box(s, "ink", Vector3(-2.8, -0.35, -0.1), Vector3(2.8, 0.35, 0.2), ["+z"]), paint)
	_moving("LatchPivot", "Latch", LATCH_AT, func(s: ConnectorShapes.Sink) -> void:
		ConnectorShapes.box(s, "black", Vector3(-9.5, 1.5, 0.0), Vector3(9.5, 4.5, 49.3))
		ConnectorShapes.box(s, "black", Vector3(-9.5, -2.0, 45.0), Vector3(9.5, 1.5, 47.5)), paint)
	for row: Array in [["VECTREX", Vector3(-78.0, 344.5, 109.4), 0.0075], ["RESET", Vector3(17.3, 35.4, 46.3), 0.0034],
			["OFF/ON  VOLUME", Vector3(53.0, 36.4, 46.3), 0.0034], ["2nd PLAYER", Vector3(17.3, 60.6, 46.3), 0.0034],
			["1st PLAYER", Vector3(71.8, 60.6, 46.3), 0.0034]]:
		_words(str(row[0]), row[1], float(row[2]))
	print("[Vectrex] primitive case: %d triangles" % int(body["tris"]))


func _mesh(parent: Node3D, part: String, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part
	mi.mesh = mesh
	parent.add_child(mi)
	mi.position = at * MM
	return mi


func _moving(pivot_name: String, part: String, at: Vector3, draw: Callable, paint: Dictionary) -> void:
	var pivot := Node3D.new()
	pivot.name = pivot_name
	add_child(pivot)
	pivot.position = at * MM
	_mesh(pivot, part, ConnectorShapes.mesh_of(draw, paint)["mesh"], Vector3.ZERO)


func _words(text: String, at: Vector3, height: float) -> void:
	var l := Label3D.new()
	l.name = "Legend"
	l.text = text
	l.font_size = 48
	l.pixel_size = height / 48.0
	l.outline_size = 0
	l.modulate = INK
	l.shaded = true
	l.double_sided = false
	l.add_to_group(PRINTED_LABEL_GROUP)
	add_child(l)
	l.position = at * MM


## The leaning plane of the hood: how far forward it is at height `y`, `z0` being its place at the
## screen's middle height.
static func lean_z(z0: float, y: float) -> float:
	return z0 - (y - 208.85) * tan(deg_to_rad(LEAN_DEG))


## The glass, bowed a little, its UVs 0 to 1 upright.
static func _glass_arrays() -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 4
	var at := func(i: int, j: int) -> void:
		var u := float(i) / float(n)
		var v := float(j) / float(n)
		var x := lerpf(-73.2, 73.2, u)
		var y := lerpf(305.4, 112.3, v)
		var bow := 4.0 * (1.0 - pow(u * 2.0 - 1.0, 2.0)) * (1.0 - pow(v * 2.0 - 1.0, 2.0))
		st.set_uv(Vector2(u, v))
		st.set_normal(Vector3(0.0, sin(deg_to_rad(LEAN_DEG)), cos(deg_to_rad(LEAN_DEG))))
		st.add_vertex(Vector3(x, y, lean_z(71.9, y) + bow) * MM)
	for i in n:
		for j in n:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				at.call(i + c.x, j + c.y)
	return st.commit_to_arrays()


## A rectangle on the leaning plane, its corners counterclockwise from the lower left.
static func _lean_rect(hx: float, y0: float, y1: float, z0: float) -> Array[Vector3]:
	return [Vector3(-hx, y0, lean_z(z0, y0)), Vector3(hx, y0, lean_z(z0, y0)), Vector3(hx, y1, lean_z(z0, y1)), Vector3(-hx, y1, lean_z(z0, y1))]


## The four sides between two such rectangles.
static func _ring(s: ConnectorShapes.Sink, role: String, a: Array[Vector3], b: Array[Vector3], toward: Vector3) -> void:
	for i in 4:
		var j := (i + 1) % 4
		var n := (a[j] - a[i]).cross(b[i] - a[i]).normalized()
		var mid := (a[i] + a[j]) * 0.5
		if n.dot(toward - mid) < 0.0:
			n = -n
		s.quad(role, a[i], a[j], b[j], b[i], n)


static func _under_arch(hx: float, top: float, bot: float, r: float) -> PackedVector2Array:
	# The front's outline, less the bay: up the outside, down the bay's walls.
	return PackedVector2Array([Vector2(-hx, bot), Vector2(-100.9, bot), Vector2(-100.9, 91.4), Vector2(100.9, 91.4), Vector2(100.9, bot),
		Vector2(hx, bot), Vector2(hx, top - r), Vector2(hx - r, top), Vector2(-hx + r, top), Vector2(-hx, top - r)])


static func _draw_body(s: ConnectorShapes.Sink) -> Dictionary:
	# The case: behind the parting line, the middle to the bay's back wall, the front round the bay.
	var mid := ConnectorShapes.rrect(240.4, 359.1, 6.0, 2, Vector2(0.0, 187.15))
	ConnectorShapes._loft(s, "rear", ConnectorShapes.rrect(233.2, 351.4, 6.0, 2, Vector2(0.0, 186.3)), -70.0, mid, 0.0)
	ConnectorShapes.face(s, "rear", ConnectorShapes.rrect(233.2, 351.4, 6.0, 2, Vector2(0.0, 186.3)), -70.0, true)
	ConnectorShapes.walls(s, "case", mid, 0.0, 46.0)
	ConnectorShapes._loft(s, "case", _under_arch(120.2, 366.7, 7.6, 6.0), 46.0, _under_arch(114.9, 358.5, 13.3, 6.0), 105.9)
	# The front over, beside and under the hood's opening.
	for q: Array in [[-114.9, 330.0, 114.9, 352.5], [-108.9, 352.5, 108.9, 358.5]]:
		s.quad("case", Vector3(q[0], q[1], 105.9), Vector3(q[2], q[1], 105.9), Vector3(q[2], q[3], 105.9), Vector3(q[0], q[3], 105.9), Vector3.BACK)
	for sx: float in [-1.0, 1.0]:
		s.quad("case", Vector3(sx * 100.9, 13.3, 105.9), Vector3(sx * 114.9, 13.3, 105.9), Vector3(sx * 114.9, 110.0, 105.9),
			Vector3(sx * 100.9, 110.0, 105.9), Vector3.BACK)
	ConnectorShapes.box(s, "smooth", Vector3(-107.0, 339.1, 105.0), Vector3(107.0, 347.6, 109.1), ["-z"])
	# The hood and its side panels, standing proud of the case; its funnel in to the overlay's frame, and the tube's mask.
	var front := _lean_rect(116.0, 96.6, 337.5, 119.65)
	var foot: Array[Vector3] = [Vector3(-123.8, 89.7, 0.0), Vector3(123.8, 89.7, 0.0), Vector3(123.8, 343.5, 0.0), Vector3(-123.8, 343.5, 0.0)]
	var back: Array[Vector3] = [Vector3(-122.0, 89.4, -33.0), Vector3(122.0, 89.4, -33.0), Vector3(122.0, 345.2, -33.0), Vector3(-122.0, 345.2, -33.0)]
	for pair: Array in [[front, foot], [foot, back]]:
		var a: Array[Vector3] = pair[0]
		var b: Array[Vector3] = pair[1]
		s.quad("case", a[1], a[2], b[2], b[1], Vector3(1.0, 0.0, 0.06).normalized())
		s.quad("case", a[3], a[0], b[0], b[3], Vector3(-1.0, 0.0, 0.06).normalized())
	s.quad("case", front[2], front[3], Vector3(-116.0, 338.5, 100.0), Vector3(116.0, 338.5, 100.0), Vector3.UP)
	s.quad("case", front[0], front[1], Vector3(116.0, 91.4, 100.0), Vector3(-116.0, 91.4, 100.0), Vector3(0.0, -0.98, 0.17).normalized())
	for i: int in [1, 3]:
		# The panels' upright back edges, down to the case.
		var sx := 1.0 if i == 1 else -1.0
		s.quad("case", Vector3(sx * 122.0, 89.4, -33.0), Vector3(sx * 122.0, 345.2, -33.0), Vector3(sx * 116.0, 345.2, -33.0),
			Vector3(sx * 116.0, 89.4, -33.0), Vector3.FORWARD)
	var mouth := _lean_rect(107.2, 105.2, 327.8, 119.65)
	var frame := _lean_rect(80.8, 108.2, 312.2, 80.9)
	var tube := _lean_rect(73.2, 112.3, 305.4, 71.6)
	_ring(s, "case", front, mouth, Vector3(0.0, 210.0, 2000.0))
	_ring(s, "smooth", mouth, frame, Vector3(0.0, 210.0, 100.0))
	_ring(s, "smooth", frame, tube, Vector3(0.0, 210.0, 2000.0))
	# The housing over the tube's neck.
	var neck0 := ConnectorShapes.rrect(196.0, 310.5, 4.0, 1, Vector2(0.0, 165.05))
	var neck1 := ConnectorShapes.rrect(154.4, 278.2, 4.0, 1, Vector2(0.0, 153.7))
	ConnectorShapes._loft(s, "rear", neck1, -161.8, neck0, -70.0)
	ConnectorShapes.face(s, "rear", neck1, -161.8, true)
	for i in 12:
		var x := -66.9 + 12.16 * float(i)
		ConnectorShapes.box(s, "cavity", Vector3(x - 2.2, 265.0, -162.0), Vector3(x + 2.2, 290.0, -161.7), ["+z"])
		ConnectorShapes.box(s, "cavity", Vector3(x - 2.2, 45.0, -162.0), Vector3(x + 2.2, 90.0, -161.7), ["+z"])
	ConnectorShapes.post(s, "cavity", Vector2(BRIGHT_AT.x, BRIGHT_AT.y), 15.7, -161.7, -162.0, 16)
	_draw_bay(s)
	_draw_slot(s)
	for foot_at: Vector2 in [Vector2(93.0, 56.0), Vector2(-93.0, 56.0), Vector2(70.2, -123.0), Vector2(-70.2, -123.0)]:
		ConnectorShapes.box(s, "black", Vector3(foot_at.x - 8.0, 0.0, foot_at.y - 8.0), Vector3(foot_at.x + 8.0, 12.0, foot_at.y + 8.0), ["+y"])
	return {}


## The bay: its back wall with the speaker's openings, the two ports in their wells, the floor and the roof.
static func _draw_bay(s: ConnectorShapes.Sink) -> void:
	var xs := [-100.9, 5.9, 29.0, 60.35, 83.45, 100.9]
	var ys := [10.0, 42.2, 57.5, 91.4]
	for i in xs.size() - 1:
		for j in ys.size() - 1:
			if j == 1 and (i == 1 or i == 3):
				continue
			s.quad("smooth", Vector3(xs[i], ys[j], 46.0), Vector3(xs[i + 1], ys[j], 46.0), Vector3(xs[i + 1], ys[j + 1], 46.0),
				Vector3(xs[i], ys[j + 1], 46.0), Vector3.BACK)
	for at: Vector3 in [PORT_1, PORT_2]:
		var well := ConnectorShapes.rrect(23.1, 15.3, 0.0, 0, Vector2(at.x, 49.85))
		ConnectorShapes.walls(s, "smooth", well, 38.0, 46.0, true)
		ConnectorShapes.face(s, "cavity", well, 38.0)
		var port := ConnectorShapes.Sink.new(s.sts, s.xf * Transform3D(Basis.IDENTITY, at * MM), s.colors)
		ConnectorShapes.dsub_socket(port, "E", true, -6.0, false)
		s.tris += port.tris
	for i in 12:
		var x := -81.7 + 5.836 * float(i)
		for span: Array in [[56.6 if i > 8 else 48.0, 77.6], [22.2 if i == 0 else 14.3, 43.0]]:
			s.quad("cavity", Vector3(x - 1.15, span[0], 46.1), Vector3(x + 1.15, span[0], 46.1), Vector3(x + 1.15, span[1], 46.1),
				Vector3(x - 1.15, span[1], 46.1), Vector3.BACK)
	ConnectorShapes.box(s, "smooth", Vector3(-100.9, 7.6, 46.0), Vector3(100.9, 12.2, 68.3), ["-z", "-x", "+x"])
	ConnectorShapes.post(s, "smooth", Vector2(RESET_AT.x, RESET_AT.y), 8.9, 46.0, 49.5, 16)
	ConnectorShapes.post(s, "black", Vector2(VOLUME_AT.x, VOLUME_AT.y), 8.35, 46.0, 50.8, 16)
	for sx: float in [-1.0, 1.0]:
		ConnectorShapes.box(s, "smooth", Vector3(minf(sx * 95.4, sx * 100.9), HINGE_AT.y - 3.1, HINGE_AT.z - 3.1),
			Vector3(maxf(sx * 95.4, sx * 100.9), HINGE_AT.y + 3.1, HINGE_AT.z + 3.1))


## The cartridge slot's frame on the right side, dark inside.
static func _draw_slot(s: ConnectorShapes.Sink) -> void:
	var x0 := 116.5
	var x1 := 122.2
	for b: Array in [[33.0, 40.2, -49.5, 37.2], [58.4, 69.5, -49.5, 37.2], [40.2, 58.4, -49.5, -42.8], [40.2, 58.4, 26.4, 37.2]]:
		ConnectorShapes.box(s, "smooth", Vector3(x0, b[0], b[2]), Vector3(x1, b[1], b[3]), ["-x"])
	s.quad("cavity", Vector3(120.6, 40.2, -42.8), Vector3(120.6, 58.4, -42.8), Vector3(120.6, 58.4, 26.4), Vector3(120.6, 40.2, 26.4), Vector3.RIGHT)
