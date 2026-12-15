## Menacer — Sega's Menacer (MK-1658, 1992) for the Genesis / Mega Drive, a
## primitive stand-in. From the photographs, Wikipedia and the core's source
## (docs/dev/menacer.md):
##
##   * A cordless pistol (Sega's "Master Module"): a round light-gray barrel with
##     an orange ring at the muzzle under a box-shaped sleeve, a grip loop whose
##     rear part is the pistol grip, the red trigger at the top of its opening,
##     and three dark buttons on the FRONT grip's front face (top, middle, and the
##     bottom one, which pauses).
##   * Six AAA cells in the rear block (here in a bay under it: the stand-in's
##     simplification, BatteryBay's layout).
##   * Two parts that come off: the skeletal shoulder STOCK and the twin-tube
##     SIGHT (Sega's Stabilizer and Binocular Modules), each on or off
##     (`has_stock`, `has_sight`; saved). "Four ways to play", the box says.
##   * No power switch: it switches itself off after 30 seconds unused, and a
##     press wakes it (Wikipedia).
##   * It talks to its receiver (MenacerReceiver, in the console's control port 2)
##     by INFRARED from the muzzle.
##
## It is a LightGun with no cord, as SuperScope is: the receiver's plug is what the
## console sees, the gun pairs with the nearest seated receiver (_repair) and
## sends its state down that port, and the infrared is a GATE (_link_ok): asleep,
## the cells flat or missing, or the receiver out of the beam or out of sight, the
## console hears a gun pointed off the screen with nothing pressed.
##
## The core, measured (Genesis Plus GX, libretro/libretro.c): "MD Menacer" is
## RETRO_DEVICE_SUBCLASS(LIGHTGUN, 1) = 516, listed on its SECOND port only; it
## reads TRIGGER as A, AUX_A as B, AUX_B as C and START as START
## (core/input_hw/lightgun.c menacer_read). So the top button is AUX_A, the middle
## AUX_B, the bottom START: the hand's stock light-gun map already sends them.
##
## Its frame: the origin is the middle of the pistol grip (where the hand holds
## it), -Z toward the muzzle, +Y up. Sizes are the RetroXR-models build's
## (sega/genesis/menacer, 0.21 mm per pixel of a square-on photograph); every
## number not stated there is an ESTIMATE.
class_name Menacer
extends LightGun


const GROUP := "menacer"
const SAVE_TYPE := "menacer"

# ── Geometry (metres, this frame; the model's, moved so its grip is the origin) ──

## Where the model's muzzle origin sits in this frame (the xenu.menacer shell
## goes on here).
const MODEL_OFFSET := Vector3(0.0, 0.0865, -0.1964)
const BARREL_Y := 0.0865
const BARREL_RADIUS := 0.0258
const MUZZLE_Z := -0.1964
const REAR_Z := 0.0545
## The muzzle sleeve, a box over the barrel's front.
const SLEEVE_Z := Vector2(-0.1964, -0.0870)
const SLEEVE_Y := Vector2(0.0724, 0.1214)
const SLEEVE_W := 0.057
## The rear block the cells are in.
const BLOCK_Z := Vector2(-0.0046, 0.0545)
const BLOCK_Y := Vector2(0.0693, 0.1123)
const BLOCK_W := 0.046
## The grip loop: the rear (pistol) grip, the front grip and the bar under them,
## each a box from one end to the other (their ends in this frame).
const REAR_GRIP := [Vector3(0.0, 0.060, -0.010), Vector3(0.0, -0.044, 0.029)]
const FRONT_GRIP := [Vector3(0.0, 0.062, -0.176), Vector3(0.0, -0.025, -0.088)]
const BOTTOM_BAR := [Vector3(0.0, -0.040, 0.022), Vector3(0.0, -0.030, -0.092)]
const LOOP_W := 0.027
const LOOP_T := 0.018
## The three buttons on the front grip's front face, top to bottom, and the way
## they go in (square to the face, back and up).
const BUTTON_AT: Array[Vector3] = [Vector3(0.0, 0.0418, -0.1508), Vector3(0.0, 0.0252, -0.133),
	Vector3(0.0, -0.0057, -0.1015)]
const BUTTON_DIR := Vector3(0.0, 0.749, 0.662)
## The trigger's pin, across the gun.
const TRIGGER_PIN := Vector3(0.0, 0.0516, -0.032)
## Where the stock and the sight meet the gun (the model's StockMount and
## SightMount), and their stand-ins' extents behind them.
const STOCK_MOUNT := Vector3(0.0, 0.0693, 0.0168)
const SIGHT_MOUNT := Vector3(0.0, 0.1123, 0.0052)
const TUBE_Y := 0.1701
const TUBE_Z := Vector2(0.0262, 0.1805)
const TUBE_X := 0.0212
const TUBE_R := 0.021

# ── The infrared (ESTIMATES: Sega's figure is that it plays best about 8 ft away) ──

const RANGE_MIN := 0.30
const RANGE_MAX := 5.0
const BEAM_HALF := 30.0
const RECEIVER_HALF := 60.0
const LOOK_TICKS := 6
const REPAIR_SECONDS := 1.0
## It switches itself off after this long with nothing pressed (Wikipedia: 30 s).
const SLEEP_SECONDS := 30.0

const SHELL := Color(0.52, 0.525, 0.52)
const DARK := Color(0.22, 0.235, 0.26)
const TUBE := Color(0.87, 0.86, 0.81)
const ORANGE := Color(0.91, 0.30, 0.15)
const RED := Color(0.87, 0.16, 0.12)
const CAP := Color(0.24, 0.24, 0.26)
const BLACK := Color(0.05, 0.05, 0.055)

## Whether the shoulder stock and the sight are on (saved; set before _ready).
@export var has_stock: bool = true
@export var has_sight: bool = true

var _receiver: MenacerReceiver = null
var _link_ok := false
var _look_tick := 0
var _repair_left := 0.0
var _supply: PowerInput = null
var _idle := 0.0
var _asleep := false
## The stand-in's (or a dressing's) nodes for the two parts: shown with the flags.
var stock_nodes: Array[Node3D] = []
var sight_nodes: Array[Node3D] = []

## What the port was last told of each button (lightgun id -> down), and whether
## the aim was off the screen: the gate's output, for the tests.
var sent: Dictionary = {}
var sent_offscreen := true


func _init() -> void:
	systemid = "genesis"
	device_names = PackedStringArray(["menacer"])


## What it runs on, for its menu's Power section.
func power_input() -> PowerInput:
	return _supply


func _ready() -> void:
	_build_body()
	super._ready()
	add_to_group(GROUP)
	_parts_from_variant()
	set_parts(has_stock, has_sight)
	_repair.call_deferred()
	print("[Menacer] ready: stock %s, sight %s" % ["on" if has_stock else "off", "on" if has_sight else "off"])


func save_type() -> String:
	return SAVE_TYPE


# ── The stock and the sight ───────────────────────────────────────────────────

## Put the stock and the sight on or off (the four ways to play).
func set_parts(stock: bool, sight: bool) -> void:
	if stock != has_stock or sight != has_sight:
		print("[Menacer] stock %s, sight %s" % ["on" if stock else "off", "on" if sight else "off"])
	has_stock = stock
	has_sight = sight
	for n: Node3D in stock_nodes:
		if is_instance_valid(n):
			n.visible = stock
	for n: Node3D in sight_nodes:
		if is_instance_valid(n):
			n.visible = sight
	_fit_shapes()


## The spawn menu's variants (SpawnCatalog, the card's row): which parts it comes
## with. A spawn sets `model_variant` (SystemModelRegistry.set_variant_of) before
## _ready; a save sets the two flags instead (PARTS_SAVED), which then win.
const PARTS_VARIANTS := {"full": [true, true], "pistol": [false, false], "stock": [true, false], "sight": [false, true]}
const VARIANT_ROWS := [
	{"id": "full", "label": "With stock and sight"},
	{"id": "pistol", "label": "Pistol only"},
	{"id": "stock", "label": "With stock"},
	{"id": "sight", "label": "With sight"},
]
const PARTS_SAVED := &"menacer_parts_saved"


## The parts its variant asks for, when no save has set them.
func _parts_from_variant() -> void:
	if has_meta(PARTS_SAVED):
		return
	var p: Array = PARTS_VARIANTS.get(str(model_variant), [])
	if p.size() == 2:
		has_stock = p[0]
		has_sight = p[1]
		print("[Menacer] spawned as '%s'" % model_variant)


# ── No cord: the receiver is the end in the console ───────────────────────────

func _spawn_cable() -> void:
	pass


func get_connected_system() -> RetroSystem:
	return null


func restore_port_connection(_system_arg: RetroSystem, _port_index: int) -> void:
	print("[Menacer] a port restore was asked of the gun: the receiver keeps the port")


func receiver() -> MenacerReceiver:
	return _receiver if is_instance_valid(_receiver) else null


func link_up() -> bool:
	return _link_ok


func is_asleep() -> bool:
	return _asleep


func _exit_tree() -> void:
	var rx := receiver()
	if rx != null and rx.scope == self:
		rx.scope = null
	_unbind()
	super._exit_tree()


# ── Pairing (SuperScope's arrangement) ────────────────────────────────────────

func _repair() -> void:
	if not is_inside_tree():
		return
	var rx := receiver()
	if rx != null and rx.is_plugged_in() and rx.scope == self:
		if rx.get_connected_system() != _connected_system or rx.get_port_index() != _port_index:
			print("[Menacer] the receiver moved to %s port %d" % [rx.get_connected_system().name, rx.get_port_index()])
			_unbind()
			_bind(rx)
		return
	var best: MenacerReceiver = null
	var best_d := INF
	for n: Node in get_tree().get_nodes_in_group(MenacerReceiver.GROUP_MENACER):
		var cand := n as MenacerReceiver
		if cand == null or not cand.is_plugged_in():
			continue
		if is_instance_valid(cand.scope) and cand.scope != self:
			continue
		var d := cand.lens_point().distance_to(window_point())
		if d < best_d:
			best = cand
			best_d = d
	if best == rx and (rx == null or _connected_system != null):
		return
	if rx != null and rx.scope == self:
		rx.scope = null
	_unbind()
	_receiver = best
	if best != null:
		best.scope = self
		print("[Menacer] paired with the receiver in %s port %d, %.2f m away"
			% [best.get_connected_system().name, best.get_port_index(), best_d])
		_bind(best)


func _bind(rx: MenacerReceiver) -> void:
	var sys := rx.get_connected_system()
	if sys == null:
		return
	on_plugged_in(sys, rx.get_port_index())
	_look_tick = LOOK_TICKS


func _unbind() -> void:
	if _connected_system == null:
		return
	var lib := _connected_system.get_libretro_node()
	if lib != null:
		var was := _link_ok
		_link_ok = false
		for lid: int in _sent_ids():
			_set_button(lib, lid, false)
		_set_aim(lib, 0, 0, true)
		_link_ok = was
	_link_ok = false
	on_unplugged()


func _sent_ids() -> Array[int]:
	var ids: Array[int] = [ControllerBindings.LIGHTGUN_TRIGGER, ControllerBindings.LIGHTGUN_AUX_A,
		ControllerBindings.LIGHTGUN_AUX_B, ControllerBindings.LIGHTGUN_START]
	for source: String in _lightgun_map:
		var lid: Variant = _lightgun_map[source]
		if lid is int and int(lid) >= 0 and not ids.has(int(lid)):
			ids.append(int(lid))
	return ids


# ── The link ──────────────────────────────────────────────────────────────────

## The gun's infrared out: the middle of the muzzle, looking forward.
func window_point() -> Vector3:
	return global_transform * Vector3(0.0, BARREL_Y, MUZZLE_Z - 0.008)


func in_sight_of(rx: MenacerReceiver) -> bool:
	return _sight_problem(rx).is_empty()


func _sight_problem(rx: MenacerReceiver) -> String:
	if rx == null or not is_instance_valid(rx) or not rx.is_inside_tree():
		return "no receiver"
	var from := window_point()
	var to := rx.lens_point()
	var d := to - from
	var dist := d.length()
	if dist < RANGE_MIN or dist > RANGE_MAX:
		return "%.2f m away (works %.2f to %.1f m)" % [dist, RANGE_MIN, RANGE_MAX]
	var fwd := -global_basis.orthonormalized().z
	var off := rad_to_deg(fwd.angle_to(d / dist))
	if off > BEAM_HALF:
		return "%.0f degrees off the beam (half %.0f)" % [off, BEAM_HALF]
	var face := rad_to_deg(rx.lens_normal().angle_to(-d / dist))
	if face > RECEIVER_HALF:
		return "%.0f degrees off the receiver's window (half %.0f)" % [face, RECEIVER_HALF]
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return ""
	var query := PhysicsRayQueryParameters3D.create(from, to, IrBus.SIGHT_MASK)
	var skip: Array[RID] = [get_rid(), rx.get_rid()]
	var console := rx.get_connected_system()
	if console != null:
		skip.append(console.get_rid())
	query.exclude = skip
	query.hit_from_inside = true
	var hit := world.direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var who: Object = hit.get("collider")
		return "%s is in the way" % (who.name if who is Node else "something")
	return ""


func _link_problem() -> String:
	if _asleep:
		return "asleep (nothing pressed for %.0f s)" % SLEEP_SECONDS
	if _supply != null and not _supply.is_live():
		return _supply.why_not()
	var rx := receiver()
	if rx == null or not rx.is_plugged_in():
		return "no receiver in a console"
	return _sight_problem(rx)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_repair_left -= delta
	if _repair_left <= 0.0:
		_repair_left = REPAIR_SECONDS
		_repair()
	_look_tick += 1
	if _look_tick < LOOK_TICKS:
		return
	_look_tick = 0
	var why := _link_problem()
	var ok := why.is_empty()
	if ok != _link_ok:
		_link_ok = ok
		print("[Menacer] link %s%s" % ["up" if ok else "down", "" if ok else ": " + why])


# ── Sleeping: no switch, off after 30 s unused ───────────────────────────────

func _process(delta: float) -> void:
	super._process(delta)
	_track_idle(delta, _any_pressed())


## Whether anything is pressed this frame (the frame's own read, LightGun's).
func _any_pressed() -> bool:
	for lid: Variant in _pressed_out:
		if bool(_pressed_out[lid]):
			return true
	return false


## Count unused time; a press wakes it and starts the count again.
func _track_idle(delta: float, pressed: bool) -> void:
	if pressed:
		_idle = 0.0
		if _asleep:
			_asleep = false
			_look_tick = LOOK_TICKS
			print("[Menacer] woken by a press")
		return
	if _asleep:
		return
	_idle += delta
	if _idle >= SLEEP_SECONDS:
		_asleep = true
		_look_tick = LOOK_TICKS
		print("[Menacer] asleep: nothing pressed for %.0f s" % SLEEP_SECONDS)


## The gate on every button: with no link the console hears nothing pressed.
func _set_button(libretro: Libretro, button: int, pressed: bool) -> void:
	var down := _told(button, pressed) and _link_ok
	sent[button] = down
	if not NetworkManager.netplay_set_lightgun_button(_connected_system, _port_index, button, down):
		libretro.SetLightgunButton(_port_index, button, down)


func _set_aim(libretro: Libretro, x: int, y: int, offscreen: bool) -> void:
	if not _link_ok:
		sent_offscreen = true
		super._set_aim(libretro, 0, 0, true)
		return
	sent_offscreen = offscreen
	super._set_aim(libretro, x, y, offscreen)


# ── Controls ──────────────────────────────────────────────────────────────────

## The three buttons are caps the hand's buttons press and a fingertip presses too
## (ControlPoke, through _anim_btns); the trigger turns on its pin (TriggerPivot).
func _cache_controls() -> void:
	for spec: Array in [["ButtonB", ControllerBindings.LIGHTGUN_AUX_A],
			["ButtonC", ControllerBindings.LIGHTGUN_AUX_B],
			["ButtonStart", ControllerBindings.LIGHTGUN_START]]:
		var m := get_node_or_null(String(spec[0])) as MeshInstance3D
		if m == null:
			push_warning("[Menacer] no %s to animate" % spec[0])
			continue
		var dir: Vector3 = m.get_meta(&"press_dir", BUTTON_DIR)
		_anim_btns.append({"node": m, "rest": m.transform, "lid": spec[1], "dir": dir})
	_trigger_pivot = get_node_or_null("TriggerPivot") as Node3D
	if _trigger_pivot != null:
		_trigger_rest = _trigger_pivot.transform


# ── Body ──────────────────────────────────────────────────────────────────────

func _build_body() -> void:
	var shell := _mat(SHELL, 0.5)
	var dark := _mat(DARK, 0.5)
	var lay := Basis(Vector3.RIGHT, PI * 0.5)
	var barrel_len := REAR_Z - MUZZLE_Z
	_cyl("Barrel", BARREL_RADIUS, barrel_len, Transform3D(lay, Vector3(0, BARREL_Y, MUZZLE_Z + barrel_len * 0.5)), shell)
	_cyl("MuzzleRing", 0.025, 0.0105, Transform3D(lay, Vector3(0, BARREL_Y, MUZZLE_Z - 0.0052)), _mat(ORANGE, 0.4))
	_cyl("Lens", 0.0195, 0.002, Transform3D(lay, Vector3(0, BARREL_Y, MUZZLE_Z - 0.0106)), _mat(BLACK, 0.1))
	_box("Sleeve", Vector3(SLEEVE_W, SLEEVE_Y.y - SLEEVE_Y.x, SLEEVE_Z.y - SLEEVE_Z.x),
		Vector3(0, (SLEEVE_Y.x + SLEEVE_Y.y) * 0.5, (SLEEVE_Z.x + SLEEVE_Z.y) * 0.5), shell)
	_box("TopBlock", Vector3(0.021, 0.007, 0.07), Vector3(0, SLEEVE_Y.y + 0.0035, MUZZLE_Z + 0.036), shell)
	var block := _box("RearBlock", Vector3(BLOCK_W, BLOCK_Y.y - BLOCK_Y.x, BLOCK_Z.y - BLOCK_Z.x),
		Vector3(0, (BLOCK_Y.x + BLOCK_Y.y) * 0.5, (BLOCK_Z.x + BLOCK_Z.y) * 0.5), shell)
	_box("RearSight", Vector3(0.014, 0.02, 0.03), Vector3(0, BARREL_Y + BARREL_RADIUS + 0.009, -0.005), shell)
	for seg: Array in [REAR_GRIP, FRONT_GRIP, BOTTOM_BAR]:
		_bar("Grip", seg[0], seg[1], shell)
	# The trigger on its pin, its finger hanging forward of the rear grip.
	var pivot := Node3D.new()
	pivot.name = "TriggerPivot"
	add_child(pivot)
	pivot.position = TRIGGER_PIN
	var trig := _box("Trigger", Vector3(0.008, 0.016, 0.008), Vector3.ZERO, _mat(RED, 0.35))
	remove_child(trig)
	pivot.add_child(trig)
	trig.position = Vector3(0, -0.012, -0.006)
	# The three buttons, square to the front grip's face.
	var face := Basis.looking_at(-BUTTON_DIR, Vector3.RIGHT)
	for i in BUTTON_AT.size():
		var b := _box(["ButtonB", "ButtonC", "ButtonStart"][i], Vector3(0.010, 0.011, 0.004), Vector3.ZERO, _mat(CAP, 0.45))
		b.transform = Transform3D(face, BUTTON_AT[i])
		b.set_meta(&"press_dir", BUTTON_DIR)
	# The stock: a beam back from its mount and a butt.
	stock_nodes.clear()
	stock_nodes.append(_bar("Stock", STOCK_MOUNT + Vector3(0, -0.005, 0.02), STOCK_MOUNT + Vector3(0, -0.06, 0.25), dark))
	stock_nodes.append(_bar("StockButt", STOCK_MOUNT + Vector3(0, 0.0, 0.28), STOCK_MOUNT + Vector3(0, -0.17, 0.26), dark))
	# The sight: its saddle over the rear block, the two tubes on top.
	sight_nodes.clear()
	sight_nodes.append(_box("SightSaddle", Vector3(0.053, 0.05, 0.11), SIGHT_MOUNT + Vector3(0, -0.02, 0.03), dark))
	for side: float in [-1.0, 1.0]:
		var tl := TUBE_Z.y - TUBE_Z.x
		sight_nodes.append(_cyl("SightTube", TUBE_R, tl, Transform3D(lay, Vector3(side * TUBE_X, TUBE_Y, (TUBE_Z.x + TUBE_Z.y) * 0.5)),
			_mat(TUBE, 0.45)))
	# Six AAA cells under the rear block (BatteryBay: the pocket, contacts, seats and
	# cover, saved and synced as every cover is).
	var bay_box := block.transform * block.get_aabb()
	var seats := BatteryBay.build(self, bay_box, {"size": "AAA", "count": 6, "along": "x", "at": [0.0, 0.0]},
		"menacer_battery_cover", SHELL, block)
	print("[Menacer] battery bay built: %d AAA seats" % seats)
	_supply = PowerInput.on(self)
	_supply.label = "Menacer (%s)" % name
	_supply.power_changed.connect(_on_supply_changed)


## The pick-up box and the ray's: the pistol, and the stock and the sight while on.
func _fit_shapes() -> void:
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	var lo := Vector3(-SLEEVE_W * 0.5, -0.05, MUZZLE_Z - 0.011)
	var hi := Vector3(SLEEVE_W * 0.5, SLEEVE_Y.y + 0.008, REAR_Z)
	if has_stock:
		lo.y = minf(lo.y, STOCK_MOUNT.y - 0.181)
		hi.z = maxf(hi.z, STOCK_MOUNT.z + 0.297)
	if has_sight:
		lo.x = minf(lo.x, -0.044)
		hi.x = maxf(hi.x, 0.044)
		hi.y = maxf(hi.y, TUBE_Y + TUBE_R)
		hi.z = maxf(hi.z, TUBE_Z.y + 0.022)
	var box := AABB(lo, hi - lo)
	if col != null:
		var shape := BoxShape3D.new()
		shape.size = box.size
		col.shape = shape
		col.position = box.get_center()
	var pointer := get_node_or_null("PointerArea/CollisionShape3D") as CollisionShape3D
	if pointer != null:
		var pbox := BoxShape3D.new()
		pbox.size = box.size + Vector3(0.01, 0.01, 0.01)
		pointer.shape = pbox
		pointer.position = box.get_center()


func _on_supply_changed(live: bool) -> void:
	print("[Menacer] cells %s" % ("in: live" if live else "out or flat: %s" % _supply.why_not()))
	_look_tick = LOOK_TICKS


func _bar(node_name: String, a: Vector3, b: Vector3, mat: Material) -> MeshInstance3D:
	var mi := _box(node_name, Vector3(LOOP_W, LOOP_T, a.distance_to(b)), (a + b) * 0.5, mat)
	mi.transform = Transform3D(Basis.looking_at(b - a, Vector3.RIGHT), (a + b) * 0.5)
	return mi


func _cyl(node_name: String, radius: float, height: float, xform: Transform3D, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 24
	cyl.rings = 1
	mi.mesh = cyl
	mi.material_override = mat
	add_child(mi)
	mi.transform = xform
	return mi


func _box(node_name: String, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	add_child(mi)
	mi.position = at
	return mi


static func _mat(color: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m
