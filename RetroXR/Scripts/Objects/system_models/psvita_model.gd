## RetroSystemModelPSVita — the Sony PlayStation Vita (PCH-1000), a primitive stand-in.
##
## Its two touch surfaces are what make it a Vita: the 5" screen and the touchpad on
## the back, each a HandheldTouchPad on a pointer of its own — the screen on port 0,
## the rear pad on port 1 — which RetroXR's vita3k reads as the two panels at once
## (ForcedCoreOptions.vita_touch pins `vita3k_rear_touch` to "pointer_port2").
##
## The rear pad has three ways in:
##   - a free hand's fingertip or the laser, the device turned over (index 2);
##   - with the Vita HELD, each holding hand's TRIGGER puts that hand's finger on
##     the pad (left index 0, right index 1, so both at once). The Vita has no
##     L2/R2 (or L3/R3), so the triggers are free: get_unsupported_button_mask
##     keeps them from the core. Where the finger lands: a tracked hand's real
##     fingertip when it is over the pad, else a rest spot on that hand's side of
##     it; the finger then follows the hand's movement across the pad, so a swipe
##     is a hand drawn across while the trigger is held.
##
## Everything else is the shared stand-in vocabulary (handheld_model.gd): the d-pad
## bars, the four face buttons, two real sticks, L/R on the top edge, START and
## SELECT; the PS button is a cap with nothing behind it (the core maps none), as the
## PSP's HOME is. VOL +/- are buttons on the top edge, POWER a sprung slide beside
## them. The game card goes into the top edge left of centre, label to the back.
##
## Layout and sizes: Sony's 182 x 83.5 x 18.6 mm and Evan-Amos's public-domain
## photographs of a PCH-1101 (Wikimedia Commons), every position in the scene an
## estimate off those; the rear pad's size is not published anywhere found, see
## docs/dev/psvita.md.
class_name RetroSystemModelPSVita
extends RetroSystemModelHandheld

## The rear pad's pointer indices: one per holding hand's trigger, one for a
## fingertip or the laser.
const REAR_LEFT_INDEX := 0
const REAR_RIGHT_INDEX := 1
const REAR_POKE_INDEX := 2
## Trigger past this puts the finger down; back under OFF lifts it.
const TRIGGER_ON := 0.6
const TRIGGER_OFF := 0.35
## Where a held hand's finger rests on the rear pad when its tip is not over the
## pad (a controller, whose "tip" is not a finger): x of the pad's half-width toward
## that hand's side, and z of its half-height toward the top edge.
const REST_X := 0.55
const REST_Z := -0.25
## Where the game card seats along the top edge, metres right of centre: left of
## centre on the PCH-1000, between POWER and the accessory port.
const CARD_X := -0.026

var _front: HandheldTouchPad = null
var _rear: HandheldTouchPad = null
## Per holding hand (by instance id): {down: bool, at: Vector2 on the pad, from:
## Vector2 where the tip projected when it went down}.
var _trigger_fingers: Dictionary = {}
var _controllers: Array[XRController3D] = []
var _motion := MotionSampler.new()


func _init() -> void:
	cart_size = MediaDimensions.cart_size("psvita")


func _ready() -> void:
	super._ready()
	await get_tree().process_frame
	if not is_inside_tree():
		return
	for node in XrControllers.all(get_tree()):
		_controllers.append(node as XRController3D)
	for pad: HandheldTouchPad in [_front, _rear]:
		if pad != null:
			pad.controllers = _controllers


func _on_shell_ready() -> void:
	_front = get_node_or_null("FrontTouch") as HandheldTouchPad
	_rear = get_node_or_null("RearTouch") as HandheldTouchPad
	if _front == null or _rear == null:
		push_warning("[PSVita] touch surface missing: front %s rear %s" % [_front != null, _rear != null])
	for pad: HandheldTouchPad in [_front, _rear]:
		if pad != null:
			pad.model = self
	if _rear != null:
		_rear.index = REAR_POKE_INDEX
	_configure_volume_buttons()
	_configure_power_led()


func configure_handheld_controls(host: Node3D) -> void:
	super.configure_handheld_controls(host)
	for pad: HandheldTouchPad in [_front, _rear]:
		if pad != null:
			pad.host = host


## The touch distances the System tab's touch feel starts from (TouchFeel).
func touch_screen_defaults_mm() -> Vector2:
	return _front.defaults_mm() if _front != null else Vector2(10.0, 16.0)


## True when this controller's hand is holding the device.
func is_holding_hand(ctrl: XRController3D) -> bool:
	if _host == null:
		return false
	var driver: Variant = VrHold.grab_driver(_host)
	if driver == null:
		return false
	if driver.primary and driver.primary.controller == ctrl:
		return true
	if driver.secondary and driver.secondary.controller == ctrl:
		return true
	return false


## No L2/R2 and no stick clicks on a Vita (the PS TV's are not this machine), and
## the triggers are the fingers on the back.
func get_unsupported_button_mask() -> int:
	return (1 << ControllerBindings.JOYPAD_L2) \
		| (1 << ControllerBindings.JOYPAD_R2) \
		| (1 << ControllerBindings.JOYPAD_L3) \
		| (1 << ControllerBindings.JOYPAD_R3)


func _process(delta: float) -> void:
	super._process(delta)   # the handheld's: it paints the picture on the panel
	if _host == null or not bool(_host.get("is_powered_on")):
		return
	if _front != null:
		_front.process_fingertips(delta)
	if _rear != null:
		_rear.process_fingertips(delta)
		_process_rear_triggers()


## Each holding hand's trigger is a finger on the rear pad.
# poke-engage: exempt (only a hand HOLDING the Vita, whose laser its holder already blocks: VrPointerBlock)
func _process_rear_triggers() -> void:
	var held: Array[XRController3D] = []
	var driver: Variant = VrHold.grab_driver(_host)
	if driver != null:
		for g: Variant in [driver.primary, driver.secondary]:
			if g != null and g.controller is XRController3D:
				held.append(g.controller as XRController3D)
	# A hand that let go of the device lifts its finger.
	for id: int in _trigger_fingers.keys():
		var still := false
		for c in held:
			if c.get_instance_id() == id:
				still = true
		if not still:
			_lift_trigger_finger(id)
	for ctrl in held:
		var left := ctrl.tracker == &"left_hand"
		var idx := REAR_LEFT_INDEX if left else REAR_RIGHT_INDEX
		var id := ctrl.get_instance_id()
		var f: Dictionary = _trigger_fingers.get(id, {"down": false, "idx": idx})
		var t := _trigger_value(ctrl)
		# Where the tip is over the pad's plane, NOT clamped to it: a controller
		# gripping the sides projects off the pad, and its movement still counts.
		var tip_l := _rear.to_local(PokeTip.tip_of(ctrl))
		var tip := Vector2(tip_l.x, tip_l.z)
		if not bool(f["down"]):
			if t < TRIGGER_ON:
				_trigger_fingers[id] = f
				continue
			f["down"] = true
			f["from"] = tip
			f["at"] = _trigger_spot(ctrl, left)
			TouchFeel.pulse(ctrl, _host)
			print("[PSVita] rear finger down: %s hand, index %d at %s" % ["left" if left else "right", idx, _rear.uv_of(f["at"])])
		elif t < TRIGGER_OFF:
			_trigger_fingers[id] = f
			_lift_trigger_finger(id)
			continue
		else:
			# Follow the hand across the pad from where the finger went down.
			var half := _rear.pad_size * 0.5
			var p: Vector2 = f["at"] + (tip - (f["from"] as Vector2))
			f["at"] = Vector2(clampf(p.x, -half.x, half.x), clampf(p.y, -half.y, half.y))
			f["from"] = tip
		_trigger_fingers[id] = f
		_rear.send_local(idx, f["at"], true)


## A hand's trigger, 0..1. A suite sets trigger_override (instance id -> value):
## an XRController3D's own reading comes from its tracker, which no suite has.
var trigger_override: Dictionary = {}


func _trigger_value(ctrl: XRController3D) -> float:
	return float(trigger_override.get(ctrl.get_instance_id(), ctrl.get_float("trigger")))


## Where a held hand's finger first lands: its real fingertip when that is over
## the pad (a tracked hand), else the rest spot on its own side.
func _trigger_spot(ctrl: XRController3D, left: bool) -> Vector2:
	var local := _rear.to_local(PokeTip.tip_of(ctrl))
	var half := _rear.pad_size * 0.5
	if absf(local.x) <= half.x and absf(local.z) <= half.y and -local.y <= 0.03 and local.y <= 0.002:
		return Vector2(local.x, local.z)
	return Vector2(half.x * REST_X * (-1.0 if left else 1.0), half.y * REST_Z)


func _lift_trigger_finger(id: int) -> void:
	var f: Dictionary = _trigger_fingers.get(id, {})
	_trigger_fingers.erase(id)
	if bool(f.get("down", false)) and _rear != null:
		_rear.send_local(int(f["idx"]), f["at"], false)
		print("[PSVita] rear finger up: index %d" % int(f["idx"]))


## The gyro: the device's own turn, on libretro's axes (x screen-right, y
## screen-top, z out of the screen; the accelerometer is RetroSystem's, every
## handheld's). Rad/s. Vita3K reads both through the sensor interface.
func _physics_process(delta: float) -> void:
	if _host == null or not bool(_host.get("is_powered_on")):
		_motion.reset()
		return
	_motion.sample(global_transform, delta)
	var w := _motion.gyro_local(global_transform.basis)
	var lib: Variant = _host.call("get_libretro_node") if _host.has_method("get_libretro_node") else null
	if lib == null or not is_instance_valid(lib):
		return
	if not NetworkManager.netplay_set_aux_sensor(_host, 0, 0,
			int(w.x * 100.0), int(-w.z * 100.0), int(w.y * 100.0), true):
		lib.SetSensorGyro(0, w.x, -w.z, w.y)


func on_power_on() -> void:
	super.on_power_on()
	_set_power_led(true)
	_push_volume()


func on_power_off() -> void:
	super.on_power_off()
	_set_power_led(false)
	for id: int in _trigger_fingers.keys():
		_lift_trigger_finger(id)
	for pad: HandheldTouchPad in [_front, _rear]:
		if pad != null:
			pad.release_all()


# --- the game card -------------------------------------------------------------

## The card goes in the TOP edge left of centre, flat, label to the back: the
## base's pose (label down, along -Z into the body) moved across to its slot.
func configure_cartridge_slot(slot: Node3D) -> void:
	super.configure_cartridge_slot(slot)
	slot.position.x = CARD_X


# --- volume --------------------------------------------------------------------

## VOL +/- are two buttons on the top edge, as the PSP's are on its face: this owns
## the level, the system menu's slider reads and sets it.
const _VOLUME_STEP := 0.1
var _volume := 1.0


func _configure_volume_buttons() -> void:
	for spec: Array in [["VolumeDown", -1.0], ["VolumeUp", 1.0]]:
		var btn := get_node_or_null(String(spec[0])) as VRButton
		if btn == null:
			push_warning("[PSVita] %s missing" % spec[0])
			continue
		var step := float(spec[1]) * _VOLUME_STEP
		btn.button_pressed.connect(func() -> void: _step_volume(step))


func get_volume() -> float:
	return _volume


func set_volume(v: float) -> void:
	_volume = clampf(v, 0.0, 1.0)
	_push_volume()


func _step_volume(delta: float) -> void:
	var was := _volume
	_volume = clampf(_volume + delta, 0.0, 1.0)
	if not is_equal_approx(_volume, was):
		_push_volume()


func _push_volume() -> void:
	var host := get_parent()
	if host != null and host.has_method("set_audio_volume"):
		host.set_audio_volume(_volume)


# --- power LED -----------------------------------------------------------------

var _power_led: MeshInstance3D = null


func _configure_power_led() -> void:
	_power_led = find_child("PowerLED", true, false) as MeshInstance3D
	_set_power_led(false)


func _set_power_led(on: bool) -> void:
	if _power_led == null:
		return
	var mat := _power_led.get_surface_override_material(0) as StandardMaterial3D
	if mat == null or not mat.resource_local_to_scene:
		mat = StandardMaterial3D.new()
		mat.resource_local_to_scene = true
		_power_led.set_surface_override_material(0, mat)
	mat.albedo_color = Color(0.05, 0.2, 0.4) if on else Color(0.05, 0.06, 0.07)
	mat.emission_enabled = on
	mat.emission = Color(0.3, 0.6, 1.0)
	mat.emission_energy_multiplier = 1.0 if on else 0.0


## No cabinet-style buttons: POWER is the slide on the top edge.
func has_eject_button() -> bool:
	return false


func configure_buttons(_power_btn: VRButton, _reset_btn: VRButton, _eject_btn: VRButton) -> void:
	pass


## The PS button gives under a fingertip and sends nothing (the core maps none).
func _poke_targets() -> Array[Dictionary]:
	var out := super._poke_targets()
	var ps := find_child("PSButton", true, false) as MeshInstance3D
	if ps != null:
		out.append(ControlPoke.button(ps, -1, Vector3.DOWN, {"depth": 0.0008}))
	return out


## The cabinet's nameplate is the system name at 80% of the body's width, which on
## a Vita runs across both sticks; the real one's small logo under the screen is a
## trademark the stand-in leaves off, as the RetroXR-models shells do.
func prints_own_name() -> bool:
	return true


## The headset jack, on the bottom edge left of the multi-use connector.
func headphone_jack() -> Dictionary:
	return edge_jack(-0.066)
