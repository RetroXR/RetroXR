## The gyro spinner (Gyro Set part 219): a motor box keyed into R.O.B.'s slot 1, a
## spindle cup on top that spins a gyro set in it, an OFF/ON slide on its front and
## one D cell behind a door underneath (the research notes; the model's SwitchPivot
## slides 5 mm along +X to ON). It spins while switched on with power: always, with
## power simulation off; with the D cell in, with it on.
class_name RobGyroSpinner
extends RobPiece

const SAVE_TYPE := "rob_gyro_spinner"
## The spindle's top as it is shown turning (the motor itself is far faster).
const SHOWN_RPS := 3.0

var _switch: VRSlider = null
var _supply: PowerInput = null
var _angle := 0.0
var _was_spinning := false
## Its motor heard (RobSpinnerSound), made on the first tick.
var _sound: RobSpinnerSound = null


func part() -> String:
	return "spinner"


func save_type() -> String:
	return SAVE_TYPE


func seat_kind() -> String:
	return "gyro"


func seat_names() -> Array[String]:
	return ["GyroSeatAnchor"]


func key_anchor() -> String:
	return "Slot1Anchor"


func key_slot() -> int:
	return 1


func power_input() -> PowerInput:
	return _supply


func switch_slider() -> VRSlider:
	return _switch


func _menu_rows() -> Array:
	var rows := super()
	rows.append({"caption": "Power", "items": ["Off", "On"], "selected": 1 if _switch != null and _switch.value >= 0.5 else 0,
		"note": "The slide on the spinner's front; it runs on one D cell underneath.",
		"choose": func(item: int) -> void:
			if _switch != null:
				_switch.set_value(float(item))})
	return rows


func is_spinning() -> bool:
	return _switch != null and _switch.value >= 0.5 and (_supply == null or _supply.is_live())


func _build_primitive() -> void:
	var holder := rig("Spinner")
	var light := RobPrim.mat(RobPrim.color(variant, "light"), 0.5)
	var lower := RobPrim.mat(RobPrim.color(variant, "dark"), 0.55)
	var a := RobPrim.aabb_of(rows(), "Spinner")
	# The body, open underneath over the D cell's bay (the model's BatteryDoor), the
	# dark lower shell a band round its foot.
	var door := RobPrim.aabb_of(rows(), "BatteryDoor")
	var door_at := anchor_local("BatteryDoorPivot").origin + door.get_center()
	var c := a.get_center()
	var hole := Rect2(door_at.x - door.size.x * 0.5 - c.x - 0.0005, door_at.z - door.size.z * 0.5 - c.z - 0.0005,
		door.size.x + 0.001, door.size.z + 0.001)
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = BatteryBay.pocketed_box(a.size, [hole] as Array[Rect2], 0.042, light)
	holder.add_child(body)
	body.position = c
	for s: float in [-1.0, 1.0]:
		RobPrim.box(holder, "Lower", Vector3(a.size.x + 0.0006, 0.015, 0.0004), Vector3(c.x, 0.0075, c.z + s * (a.size.z * 0.5 + 0.0002)), lower)
		RobPrim.box(holder, "Lower", Vector3(0.0004, 0.015, a.size.z + 0.0006), Vector3(c.x + s * (a.size.x * 0.5 + 0.0002), 0.0075, c.z), lower)
	# The spindle on top, its cup's black rubber rim.
	var top := rig("Top")
	RobPrim.cyl(top, "Spindle", 0.0132, 0.0132, 0.024, Transform3D(Basis.IDENTITY, Vector3(0, 0.012, 0)), lower)
	RobPrim.cyl(top, "Cup", 0.0132, 0.0115, 0.0053, Transform3D(Basis.IDENTITY, Vector3(0, 0.0266, 0)),
		RobPrim.mat(RobPrim.RUBBER, 0.85))
	RobPrim.box(top, "Mark", Vector3(0.002, 0.0006, 0.010), Vector3(0, 0.0296, 0.006), light)
	# The key out to slot 1.
	var key := anchor_local("Slot1Anchor")
	RobPrim.bar(holder, "Arm", Vector2(a.get_center().x, a.get_center().z), Vector2(key.origin.x, key.origin.z),
		0.010, 0.008, 0.032, light)
	RobPrim.box(holder, "Key", Vector3(0.0117, 0.018, 0.004), key.origin + key.basis * Vector3(0, -0.01, -0.002), light, key.basis)
	_build_switch()
	var seats := RobPrim.build_bay(self, [rig("BatteryD1")], "D", door_at, door.size,
		"rob_spinner_battery_door", RobPrim.color(variant, "dark"), holder, 0.041)
	_supply = PowerInput.on(self)
	_supply.label = "Gyro Spinner (%s)" % name
	print("[ROB] %s: %d D seat" % [name, seats])
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		var shape := BoxShape3D.new()
		shape.size = a.size
		col.shape = shape
		col.position = a.get_center()
	# The spindle and its cup: with the motor box alone, a loose gyro that missed the
	# cup came to rest on the box, the spindle through its disc.
	var t := RobPrim.aabb_of(rows(), "Top")
	var post := CollisionShape3D.new()
	post.name = "SpindleShape"
	var cyl := CylinderShape3D.new()
	cyl.radius = t.size.x * 0.5
	cyl.height = t.size.y
	post.shape = cyl
	add_child(post)
	post.position = anchor_local("SpinPivot").origin + t.get_center()


func _build_switch() -> void:
	var pivot := rig("SwitchPivot")
	# The model's knob stands 0.2 mm proud of the front: on the stand-in it reaches
	# 2.5 mm out, in a dark guide plate the length of its throw, or it cannot be seen.
	var k := RobPrim.aabb_of(rows(), "Switch")
	k.size.z += 0.0025
	var knob := RobPrim.box_aabb(rig("Switch"), "Knob", k, RobPrim.mat(RobPrim.BLACK, 0.45))
	var front := RobPrim.aabb_of(rows(), "Spinner").end.z
	var face := Vector3(pivot.position.x + 0.005, pivot.position.y + k.get_center().y, front + 0.0002)
	RobPrim.box(rig("Spinner"), "SwitchPlate", Vector3(0.0125, 0.0056, 0.0004), face, RobPrim.mat(Color(0.18, 0.18, 0.19), 0.6))
	var slider := VRSlider.new()
	slider.name = "SpinnerSwitch"
	slider.axis_local = Vector3(1, 0, 0)
	slider.travel = 0.005
	slider.steps = 2
	slider.value = 0.0
	slider.collision_layer = 1 | (1 << 20)
	slider.engage_radius = 0.014
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.014, 0.010, 0.010)
	col.shape = box
	slider.add_child(col)
	pivot.add_child(slider)
	slider.position = Vector3(0.0025, 0, 0.001)
	slider.set_knob_mesh(knob)
	slider.value_changed.connect(func(v: float) -> void:
		print("[ROB] %s switched %s" % [name, "ON" if v >= 0.5 else "OFF"]))
	_switch = slider


func spinner_sound() -> RobSpinnerSound:
	return _sound


func _exit_tree() -> void:
	if _sound != null:
		_sound.silence()


func _physics_process(delta: float) -> void:
	super(delta)
	var spinning := is_spinning()
	if _sound == null:
		_sound = RobSpinnerSound.new()
		_sound.name = "SpinnerSound"
		add_child(_sound)
		_sound.setup(rig("Spinner"))
	_sound.tick(delta, spinning)
	if spinning != _was_spinning:
		_was_spinning = spinning
		print("[ROB] %s %s" % [name, "spinning" if spinning else "stopped" + (
			"" if _switch == null or _switch.value < 0.5 else ": %s" % _supply.why_not())])
	if spinning:
		_angle = fmod(_angle + SHOWN_RPS * TAU * delta, TAU)
		var pivot := rig("SpinPivot")
		if pivot != null:
			pivot.rotation = Vector3(0, _angle, 0)
