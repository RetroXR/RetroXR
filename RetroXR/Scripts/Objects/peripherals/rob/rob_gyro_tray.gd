## The gyro tray (Gyro Set part 218): it holds controller 2 and presses its buttons.
## Keyed into R.O.B.'s slots 2 and 3 (the manual), it carries two caps on posts, the
## red one on slot 2's side and the blue on slot 3's, where the robot's hands come
## down; a lever runs from under each cap to the rail the controller stands in. A
## spinning gyro set on a cap pushes it down 2.5 mm (its weight), the lever tips,
## and its head presses the controller's button: red A, blue B (the US manual).
##
## The controller: any NES or Famicom pad let go standing in the rail's groove
## (near ControllerAnchor) stands there, face toward the levers, its cord edge up,
## and is held until a hand takes it. The press goes into the pad
## (AnimatedController.set_external_buttons), so it reaches the core through the
## pad's own port, netplay route and caps exactly as a thumb's does.
class_name RobGyroTray
extends RobPiece

const SAVE_TYPE := "rob_gyro_tray"
const SOURCE := &"rob_gyro_tray"
const RED_SEAT := "GyroSeat2Anchor"
const BLUE_SEAT := "GyroSeat3Anchor"
const CAP_TRAVEL := 0.0025
const LEVER_TIP := 0.06
## A pad let go this near its standing place stands in the rail.
const PAD_REACH := 0.12
const PAD_POLL_TICKS := 3
## The pad standing in the rail, in ControllerAnchor's frame: its face (+Y) toward
## the levers (+Z), its cord edge (-Z) up, its middle 32 mm over the groove's floor
## (the game's NES pad is 64 mm front to back).
const PAD_STAND := Transform3D(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0), Vector3(0, 0.032, 0))

var _pad: AnimatedController = null
var _mask := -1
var _was_held: Dictionary = {}
var _poll := 0


func part() -> String:
	return "tray"


func save_type() -> String:
	return SAVE_TYPE


func seat_kind() -> String:
	return "gyro"


func seat_names() -> Array[String]:
	return [RED_SEAT, BLUE_SEAT]


func key_anchor() -> String:
	return "Slot2Anchor"


func key_slot() -> int:
	return 2


func key_slots() -> Array[int]:
	return [2, 3]


func standing_pad() -> AnimatedController:
	return _pad if _pad != null and is_instance_valid(_pad) else null


## What the caps press now (libretro joypad bits).
func pressed_mask() -> int:
	var m := 0
	if occupant(RED_SEAT) != null:
		m |= 1 << ControllerBindings.JOYPAD_A
	if occupant(BLUE_SEAT) != null:
		m |= 1 << ControllerBindings.JOYPAD_B
	return m


func _build_primitive() -> void:
	var holder := rig("Tray")
	var light := RobPrim.mat(RobPrim.color(variant, "light"), 0.5)
	var dark := RobPrim.mat(RobPrim.color(variant, "dark"), 0.55)
	var red := anchor_local("CapRedPivot").origin
	var blue := anchor_local("CapBluePivot").origin
	var pad_at := anchor_local("ControllerAnchor")
	var rail := Vector2(pad_at.origin.x, pad_at.origin.z)
	var back := pad_at.basis.z * 0.011
	var junction := Vector2((red.x + blue.x) * 0.5, (red.z + blue.z) * 0.5)
	for c: Vector3 in [red, blue]:
		RobPrim.cyl(holder, "Post", 0.007, 0.008, 0.0386, Transform3D(Basis.IDENTITY, Vector3(c.x, 0.0193, c.z)), light)
		RobPrim.bar(holder, "Arm", Vector2(c.x, c.z), junction, 0.009, 0.007, 0.0295, light)
	RobPrim.bar(holder, "Spine", junction, rail - Vector2(back.x, back.z) * 2.0, 0.029, 0.016, 0.025, dark)
	# The rail: a floor and two walls either side of the 17 mm groove.
	var rail_node := Node3D.new()
	rail_node.name = "Rail"
	holder.add_child(rail_node)
	rail_node.transform = pad_at
	RobPrim.box(rail_node, "Floor", Vector3(0.104, 0.004, 0.022), Vector3(0, -0.002, 0), light)
	for z: float in [-0.00975, 0.00975]:
		RobPrim.box(rail_node, "Wall", Vector3(0.104, 0.016, 0.0025), Vector3(0, 0.006, z), light)
	# The keys into slots 2 and 3, and the outriggers out to them.
	for k: Array in [["Slot2Anchor", red], ["Slot3Anchor", blue]]:
		var key := anchor_local(k[0])
		var post: Vector3 = k[1]
		RobPrim.bar(holder, "Outrigger", Vector2(post.x, post.z), Vector2(key.origin.x, key.origin.z), 0.009, 0.006, 0.033, light)
		RobPrim.box(holder, "Key", Vector3(0.0117, 0.018, 0.004), key.origin + key.basis * Vector3(0, -0.01, -0.002), light, key.basis)
	# The caps on their pivots, red A and blue B.
	RobPrim.cyl(rig("CapRed"), "Cap", 0.0145, 0.0145, 0.005, Transform3D(Basis.IDENTITY, Vector3(0, -0.0021, 0)),
		RobPrim.mat(RobPrim.CAP_RED, 0.35))
	RobPrim.cyl(rig("CapBlue"), "Cap", 0.0145, 0.0145, 0.005, Transform3D(Basis.IDENTITY, Vector3(0, -0.0021, 0)),
		RobPrim.mat(RobPrim.CAP_BLUE, 0.35))
	# The levers, each from under its cap to the rail's middle.
	var lever_mat := RobPrim.mat(RobPrim.color(variant, "dark").darkened(0.15), 0.6)
	for l: Array in [["LeverRed", red], ["LeverBlue", blue]]:
		var pivot := anchor_local(l[0] + "Pivot").origin
		var lever := rig(l[0])
		var start: Vector3 = l[1]
		var end := pad_at.origin - back * 1.6
		RobPrim.bar(lever, "Lever", Vector2(start.x - pivot.x, start.z - pivot.z), Vector2(end.x - pivot.x, end.z - pivot.z),
			0.008, 0.004, 0.0, lever_mat)
	_fit_shapes(red, blue, junction, rail, pad_at)


func _fit_shapes(red: Vector3, blue: Vector3, junction: Vector2, rail: Vector2, pad_at: Transform3D) -> void:
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		var d := Vector2(red.x - blue.x, red.z - blue.z)
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.03, 0.044, d.length() + 0.03)
		col.shape = shape
		col.transform = Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), Vector3(junction.x, 0.022, junction.y))
	var spine := CollisionShape3D.new()
	var sd := rail - junction
	var sshape := BoxShape3D.new()
	sshape.size = Vector3(0.029, 0.033, sd.length())
	spine.shape = sshape
	add_child(spine)
	spine.transform = Transform3D(Basis(Vector3.UP, atan2(sd.x, sd.y)), Vector3((junction.x + rail.x) * 0.5, 0.0165, (junction.y + rail.y) * 0.5))
	var rail_col := CollisionShape3D.new()
	var rshape := BoxShape3D.new()
	rshape.size = Vector3(0.104, 0.004, 0.022)
	rail_col.shape = rshape
	add_child(rail_col)
	rail_col.transform = pad_at * Transform3D(Basis.IDENTITY, Vector3(0, -0.002, 0))


func _physics_process(delta: float) -> void:
	super(delta)
	_poll -= 1
	if _poll <= 0:
		_poll = PAD_POLL_TICKS
		_watch_pads()
	var pad := standing_pad()
	if pad != null:
		pad.freeze = true
		pad.global_transform = anchor_xform("ControllerAnchor") * PAD_STAND
	var m := pressed_mask()
	if m != _mask:
		_mask = m
		_show_caps(m)
		if pad != null:
			pad.set_external_buttons(SOURCE, m)
		print("[ROB] %s caps: red %s, blue %s -> %s" % [name, "down" if m & (1 << ControllerBindings.JOYPAD_A) else "up",
			"down" if m & (1 << ControllerBindings.JOYPAD_B) else "up", pad.name if pad != null else "no controller"])


func _show_caps(m: int) -> void:
	var red_down := (m & (1 << ControllerBindings.JOYPAD_A)) != 0
	var blue_down := (m & (1 << ControllerBindings.JOYPAD_B)) != 0
	for c: Array in [["CapRedPivot", "LeverRedPivot", red_down], ["CapBluePivot", "LeverBluePivot", blue_down]]:
		var cap := rig(c[0])
		if cap != null:
			cap.position = anchor_local(c[0]).origin - Vector3(0, CAP_TRAVEL if c[2] else 0.0, 0)
		var lever := rig(c[1])
		if lever != null:
			lever.rotation = Vector3(LEVER_TIP if c[2] else 0.0, 0, 0)


## A pad that a hand has just let go near the rail stands in it.
func _watch_pads() -> void:
	if standing_pad() != null:
		return
	var stand := anchor_xform("ControllerAnchor") * PAD_STAND
	for n: Node in get_tree().get_nodes_in_group(&"hand_held_device"):
		var pad := n as AnimatedController
		if pad == null or not (pad.systemid in ["nes", "famicom"]):
			continue
		var key := pad.get_instance_id()
		var held := RobPiece.player_holds(pad)
		var was := bool(_was_held.get(key, false))
		_was_held[key] = held
		if was and not held and pad == _pad_left:
			_pad_left = null
			if pad.global_position.distance_to(stand.origin) <= PAD_REACH:
				print("[ROB] %s: %s let go where it was lifted from; it stays out" % [name, pad.name])
				continue
		if was and not held and pad.global_position.distance_to(stand.origin) <= PAD_REACH:
			stand_pad(pad)
			return


## Stand `pad` in the rail (a hand let it go there, or a save had it there).
func stand_pad(pad: AnimatedController) -> void:
	if pad == null or standing_pad() == pad:
		return
	release_pad()
	_pad = pad
	add_collision_exception_with(pad)
	pad.freeze = true
	pad.global_transform = anchor_xform("ControllerAnchor") * PAD_STAND
	pad.picked_up.connect(_on_pad_taken, CONNECT_ONE_SHOT)
	pad.ray_grabbed.connect(_on_pad_ray_taken, CONNECT_ONE_SHOT)
	_mask = -1
	print("[ROB] %s: %s stands in the tray" % [name, pad.name])


func release_pad() -> void:
	var pad := standing_pad()
	_pad = null
	if pad == null:
		return
	pad.set_external_buttons(SOURCE, 0)
	if pad.picked_up.is_connected(_on_pad_taken):
		pad.picked_up.disconnect(_on_pad_taken)
	if pad.ray_grabbed.is_connected(_on_pad_ray_taken):
		pad.ray_grabbed.disconnect(_on_pad_ray_taken)
	remove_collision_exception_with(pad)
	print("[ROB] %s: %s out of the tray" % [name, pad.name])


func _on_pad_ray_taken(p: Variant, _by: Variant) -> void:
	_on_pad_taken(p)


func _on_pad_taken(_p: Variant) -> void:
	var pad := standing_pad()
	_pad_left = pad
	release_pad()
	if pad != null:
		pad.restore_freeze = false


func _enter_tree() -> void:
	if not XRToolsGrabDriver.seat_previewers.has(_pad_preview):
		XRToolsGrabDriver.seat_previewers.append(_pad_preview)


func _exit_tree() -> void:
	XRToolsGrabDriver.seat_previewers.erase(_pad_preview)
	release_pad()


## An NES or Famicom pad held near the empty rail is drawn standing in it (the
## held-object preview), where _watch_pads stands it when let go.
func _pad_preview(target: Node3D, want: Transform3D) -> Variant:
	var pad := target as AnimatedController
	if pad == null or not (pad.systemid in ["nes", "famicom"]) or standing_pad() != null or has_meta(&"rob_picture"):
		return null
	var stand := anchor_xform("ControllerAnchor") * PAD_STAND
	var near := want.origin.distance_to(stand.origin) <= PAD_REACH
	if pad == _pad_left:
		# Just taken out of the rail: not drawn back in until carried out of reach once.
		if near:
			return null
		_pad_left = null
	return stand if near else null


## The pad just lifted out of the rail, until it has been carried out of reach.
var _pad_left: AnimatedController = null


## Its menu: the controller it holds, besides the piece's own rows.
func _menu_rows() -> Array:
	var rows := super()
	rows.append({"caption": "Controller", "items": ["None", "Stand the nearest NES pad in it"],
		"selected": 1 if standing_pad() != null else 0,
		"note": "Controller 2 stands in the rail; a gyro on the red cap holds A, on the blue B.",
		"choose": func(item: int) -> void:
			if item == 0:
				release_pad()
				return
			var best: AnimatedController = null
			var best_d := MENU_REACH
			for n: Node in get_tree().get_nodes_in_group(&"hand_held_device"):
				var pad := n as AnimatedController
				if pad == null or not (pad.systemid in ["nes", "famicom"]) or RobPiece.player_holds(pad):
					continue
				var d := pad.global_position.distance_to(global_position)
				if d < best_d:
					best_d = d
					best = pad
			if best == null:
				print("[ROB] %s: no NES or Famicom pad within %.0f m" % [name, MENU_REACH])
				return
			stand_pad(best)})
	return rows


func save_links() -> Dictionary:
	var out := super()
	if standing_pad() != null:
		out["rob_pad"] = standing_pad()
	return out
