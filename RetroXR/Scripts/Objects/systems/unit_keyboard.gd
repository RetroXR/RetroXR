## UnitKeyboard -- the keys of an expansion unit that IS a keyboard (the Amiga 1000's, on
## its lead to the computer's KEYBOARD jack).
##
## A unit whose row names `keyboard` grows one of these: a VRButton on every cap its body
## (or a mod's shell) carries as Key_<n> under Key_<n>Pivot, each pivot's -Y the way that
## cap is pressed (the GLB's own empties; Amiga1000KeyboardBody builds the same). A press
## goes to the console the unit is joined to (RetroExpansion.get_host) through its
## `_core_key`, the path a built-in keyboard (RetroSystemModelC64Wedge) and the desk's own
## keyboard take, so netplay and the core see one state. Nothing goes to a computer that is
## off or that the keyboard is not plugged into. The console reports every key that reached
## the core back (on_core_key), which moves the cap: a key typed on the desk's keyboard
## moves its cap here too.
##
## CAPS LOCK latches as PUAE's does: the core flips it on each press, so its cap stays down
## (and its lamp lit) from one press to the next. On a built body the legends and that lamp
## are put on the caps here; a mod's shell has its own printed caps and lamp.
##
## The PC-9800's CAPS (LOCKING) is a key that stays down by itself, and np2kai reads it as held for as
## long as it is: one press sends it down, the next lets it up. Its lamp is CapsLamp on the case, on a
## mod's shell too. A key with a negative code has nothing to send: only its cap moves.
class_name UnitKeyboard
extends Node3D

const NODE_NAME := "UnitKeyboard"
## A key stays down at least this long however short the touch (s), and a cap moves in
## this long.
const KEY_MIN_HOLD := 0.1
const KEY_TWEEN := 0.04
const KEY_REACH := 0.009
const KEY_META := &"unit_key_code"
## The case's boxes stop this far under the caps' tops (m): under the keys' own boxes.
const CASE_UNDER := 0.007
## Caps this near in depth are one row (m).
const ROW_SAME := 0.005

## `keyboard` value -> [the key table (AmigaKeycaps rows), how far a cap goes down (m),
## RETURN's upper row in key units (AmigaKeycaps.RETURN_UPPER_U)].
static func _layout(kind: String) -> Array:
	match kind:
		"amiga1000":
			return [Amiga1000KeyboardBody.KEYS, Amiga1000KeyboardBody.TRAVEL, float(AmigaKeycaps.RETURN_UPPER_U["a1000"])]
		"pc98":
			return [Pc98KeyboardBody.KEYS, Pc98KeyboardBody.TRAVEL, Pc98KeyboardBody.RETURN_UPPER_U]
		"fmtowns":
			return [FmTownsKeyboardBody.KEYS, FmTownsKeyboardBody.TRAVEL, FmTownsKeyboardBody.RETURN_UPPER_U]
		"x68000":
			return [_x68000_rows(), X68000KeyboardBody.TRAVEL, 0.0]
	return []


## `keyboard` value -> the RETROKs that lock down until pressed again.
const LOCKING := {"pc98": [AmigaKeycaps.CAPS_LOCK]}
## `keyboard` value -> the way every cap is pressed, in the unit's frame. The PC-9801 keyboard's model
## leaves its pivots level over a sloping deck, so -Y would send its caps down askew.
const PRESS_WAYS := {"pc98": Pc98KeyboardBody.PRESS_DIR, "fmtowns": FmTownsKeyboardBody.PRESS_DIR}
## `keyboard` value -> its legends' color on a built body, where the caps are dark.
const LEGENDS := {"fmtowns": FmTownsKeyboardBody.LEGEND}
## A lamp on the case, lit by the locked CAPS (the PC-9800's is red).
const PANEL_LAMP := "CapsLamp"
const PANEL_LAMP_ON := Color(1.0, 0.12, 0.06)


## The X68000's table as these rows. Its lamps are not CAPS LOCK's alone, and none of its keys latches.
static func _x68000_rows() -> Array:
	var out: Array = []
	for row: Array in X68000KeyboardBody.KEYS:
		out.append([row[0], row[1], row[2], (row[3] as Vector3) * 0.001, float(row[4]), float(row[5]), false, false, int(row[6])])
	return out


var unit: RetroExpansion = null
var keyboard := ""
var _travel := 0.0035
var _return_upper := 0.0
## RETROK -> [cap Node3D, its rest position]
var _caps: Dictionary = {}
var _keys: Array[VRButton] = []
## RETROK -> [VRButton, msec pressed]
var _down: Dictionary = {}
## RETROK -> on (CAPS LOCK)
var _toggled: Dictionary = {}
## RETROK -> down (LOCKING)
var _locked: Dictionary = {}
var _caps_led: MeshInstance3D = null
var _panel_lamp: MeshInstance3D = null
var _panel_lit: StandardMaterial3D = null
## A keyboard whose lamps come and go with their keys (the X68000's): RETROK -> [the lamp's own
## material, its color lit, on]. px68k does not say which lamps the machine has lit; each press of
## a lamp key turns its lamp over, which is what the core itself supposes until a program sets them.
var _lamps: Dictionary = {}
## The way a cap goes down in its pivot's frame: along its -Y, but for a mod's pivots that stand upright.
var _press := Vector3.DOWN
var _tweens: Dictionary = {}
var _was_powered := false


## Grows the keys on `u` when its row names a keyboard. Called once the unit's body or
## shell is in place.
static func build(u: RetroExpansion) -> UnitKeyboard:
	var kind := str(ExpansionCatalog.field_of(u.expansion_id, "keyboard"))
	if kind.is_empty():
		return null
	var layout := _layout(kind)
	if layout.is_empty():
		push_warning("[UnitKeyboard] %s: no keyboard '%s'" % [u.expansion_id, kind])
		return null
	var kb := UnitKeyboard.new()
	kb.name = NODE_NAME
	kb.unit = u
	kb.keyboard = kind
	kb._travel = float(layout[1])
	kb._return_upper = float(layout[2])
	u.add_child(kb)
	kb._wire(layout[0])
	kb._step_case(layout[0])
	return kb


## The unit's body and pointer boxes stepped down under the caps, a strip a row. One box to the back row's height
## stood over the sloping front rows, deeper than InteractionResolver lets a control win from inside its host
## (ENCLOSURE_DEPTH), so the desktop pointer took the keyboard for every key toward the typist.
func _step_case(table: Array) -> void:
	var body := unit.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var target := unit.get_node_or_null("PointerArea/CollisionShape3D") as CollisionShape3D
	if body == null or target == null or not (body.shape is BoxShape3D):
		push_warning("[UnitKeyboard] %s: no box of its own to step under the caps" % unit.expansion_id)
		return
	# [middle of the row, its lowest cap top], back to front. RETURN is two rows deep and is in neither.
	var rows: Array[Vector2] = []
	for row: Array in table:
		var entry: Variant = _caps.get(int(row[2]))
		if entry == null or float(row[5]) > 1.0:
			continue
		var at := unit.global_transform.affine_inverse() * ((entry as Array)[0] as Node3D).global_position
		var found := false
		for i in rows.size():
			if absf(rows[i].x - at.z) < ROW_SAME:
				rows[i].y = minf(rows[i].y, at.y)
				found = true
				break
		if not found:
			rows.append(Vector2(at.z, at.y))
	if rows.is_empty():
		return
	rows.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var size := (body.shape as BoxShape3D).size
	var whole := AABB(body.position - size * 0.5, size)
	for i in rows.size():
		var back := whole.position.z if i == 0 else (rows[i - 1].x + rows[i].x) * 0.5
		var front := whole.end.z if i == rows.size() - 1 else (rows[i].x + rows[i + 1].x) * 0.5
		var top := clampf(rows[i].y - CASE_UNDER, whole.position.y + 0.002, whole.end.y)
		var strip := AABB(Vector3(whole.position.x, whole.position.y, back), Vector3(size.x, top - whole.position.y, front - back))
		for first: CollisionShape3D in [body, target]:
			var col := first
			if i > 0:
				col = CollisionShape3D.new()
				col.name = "%sRow%d" % [first.name, i + 1]
				first.get_parent().add_child(col)
			var box := BoxShape3D.new()
			box.size = strip.size
			col.shape = box
			col.position = strip.get_center()
	print("[UnitKeyboard] %s: its case stepped under %d rows of caps" % [unit.expansion_id, rows.size()])


func _wire(table: Array) -> void:
	var shell := unit.get_node_or_null("Shell") as Node3D
	if shell == null:
		push_warning("[UnitKeyboard] %s: no body or shell to find caps on" % unit.expansion_id)
		return
	var built := shell.has_meta(UnitBody.META_KIND)
	var missing := 0
	for row: Array in table:
		var key_name := str(row[0])
		var cap := shell.find_child("Key_%s" % key_name, true, false) as Node3D
		if cap == null and keyboard == "x68000":
			# The model's own names, and its pivots upright.
			cap = shell.find_child("Key%s" % key_name, true, false) as Node3D
			_press = X68000KeyboardBody.PRESS_DIR
		if cap == null:
			missing += 1
			continue
		var code := int(row[2])
		var units := float(row[4])
		var depth := float(row[5])
		_caps[code] = [cap, cap.position]
		if (LOCKING.get(keyboard, []) as Array).has(code):
			_locked[code] = false
			_panel_lamp = shell.find_child(PANEL_LAMP, true, false) as MeshInstance3D
		elif code == AmigaKeycaps.CAPS_LOCK and keyboard == "amiga1000":
			_toggled[code] = false
		if built:
			var upper := _return_upper if code == 13 else 0.0
			var legend := str(row[1])
			if not legend.is_empty():
				var label := AmigaKeycaps.legend(legend, minf(units, upper) if upper > 0.0 else units, depth, LEGENDS.get(keyboard, AmigaKeycaps.LEGEND_DARK))
				if upper > 0.0:
					label.position += AmigaKeycaps.return_legend_at(units, depth, upper)
				cap.add_child(label)
			if bool(row[7]):
				_caps_led = AmigaKeycaps.caps_led(depth)
				cap.add_child(_caps_led)
		if row.size() > 8 and int(row[8]) != X68000KeyboardBody.NONE:
			_add_lamp(cap as MeshInstance3D, code, int(row[8]) == X68000KeyboardBody.GREEN, built)
		_add_key(cap, code, AmigaKeycaps.base_size(units, depth))
	print("[UnitKeyboard] %s: %d keys wired (%s), %d caps not on its %s" % [unit.expansion_id, _keys.size(),
		keyboard, missing, "body" if built else "shell"])


## A lamp key's window: a lens at the front edge of a built cap's top, the model's own window on a mod's.
func _add_lamp(cap: MeshInstance3D, code: int, green: bool, built: bool) -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color8(74, 78, 81)
	glass.roughness = 0.4
	glass.emission_enabled = true
	glass.emission_energy_multiplier = 0.0
	var lit := Color(0.2, 1.0, 0.3) if green else Color(1.0, 0.12, 0.08)
	glass.emission = lit
	if built:
		var lens := MeshInstance3D.new()
		lens.name = "Lamp"
		var box := BoxMesh.new()
		box.size = Vector3(0.0046, 0.0006, 0.0025)
		lens.mesh = box
		lens.material_override = glass
		cap.add_child(lens)
		lens.position = Vector3(0.0, 0.0, 0.0051)
	else:
		var found := false
		for i in cap.mesh.get_surface_count():
			var was := cap.mesh.surface_get_material(i)
			if was != null and was.resource_name.contains("Lamp"):
				cap.set_surface_override_material(i, glass)
				found = true
		if not found:
			push_warning("[UnitKeyboard] %s: no lamp window on %s" % [unit.expansion_id, cap.name])
	_lamps[code] = [glass, lit, false]


func _set_lamp(code: int, on: bool) -> void:
	var lamp: Array = _lamps[code]
	lamp[2] = on
	(lamp[0] as StandardMaterial3D).emission_energy_multiplier = 2.0 if on else 0.0


## A touch zone on the cap's pivot, the cap's footprint, its outline the cap's.
func _add_key(cap: Node3D, code: int, footprint: Vector2) -> void:
	var key := VRButton.new()
	key.name = "KeyButton_%d" % code
	key.trigger_radius = KEY_REACH
	key.depress_depth = 0.001
	key.state_tint = false
	key.set_meta(KEY_META, code)
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(footprint.x - 0.002, 0.006, footprint.y - 0.002)
	col.shape = box
	col.position = Vector3(0.0, -0.003, 0.0)
	key.add_child(col)
	var mark := MeshInstance3D.new()
	mark.name = "ButtonMesh"
	var speck := BoxMesh.new()
	speck.size = Vector3(0.001, 0.001, 0.001)
	mark.mesh = speck
	mark.visible = false
	key.add_child(mark)
	cap.get_parent().add_child(key)
	key.transform = cap.transform
	if cap is MeshInstance3D:
		key.set_outline_mesh(cap)
	key.depress_axis = Vector3.DOWN
	key.button_pressed.connect(_on_key.bind(key))
	_keys.append(key)


## The key buttons, for tests and probes.
func key_buttons() -> Array[VRButton]:
	return _keys


func cap_of(code: int) -> Node3D:
	var entry: Variant = _caps.get(code)
	return (entry as Array)[0] as Node3D if entry is Array else null


func cap_rest(code: int) -> Vector3:
	var entry: Variant = _caps.get(code)
	return (entry as Array)[1] if entry is Array else Vector3.ZERO


## Whether a lamp key's lamp is lit.
func lamp_lit(code: int) -> bool:
	return _lamps.has(code) and bool((_lamps[code] as Array)[2])


func is_toggled(code: int) -> bool:
	return bool(_toggled.get(code, _locked.get(code, false)))


func _host() -> RetroSystem:
	return unit.get_host() if is_instance_valid(unit) else null


func _powered() -> bool:
	var host := _host()
	return host != null and host.is_powered_on


func _on_key(key: VRButton) -> void:
	var code := int(key.get_meta(KEY_META))
	if not _powered():
		return
	if _locked.has(code):
		_send(code, not bool(_locked[code]))
		return
	if _down.has(code):
		return
	_down[code] = [key, Time.get_ticks_msec()]
	_send(code, true)


func _process(_delta: float) -> void:
	var powered := _powered()
	if _was_powered and not powered:
		_release_all()
	_was_powered = powered
	if _down.is_empty():
		return
	var now := Time.get_ticks_msec()
	for code: int in _down.keys():
		var entry: Array = _down[code]
		var key := entry[0] as VRButton
		if (not is_instance_valid(key) or not key.is_held()) and now - int(entry[1]) >= int(KEY_MIN_HOLD * 1000.0):
			_down.erase(code)
			_send(code, false)


## To the console; the cap moves at once (CAPS LOCK's on the core's word, on_core_key).
func _send(code: int, down: bool) -> void:
	if not _toggled.has(code):
		_show_key(code, down)
	if _locked.has(code):
		_lock(code, down)
	if code < 0:
		return
	var host := _host()
	if host != null:
		host._core_key(code, down)


## The console's word that a key reached the core, from any source.
func on_core_key(code: int, down: bool) -> void:
	if _toggled.has(code):
		if down:
			var on := not bool(_toggled[code])
			_toggled[code] = on
			_show_key(code, on)
			AmigaKeycaps.set_caps_led(_caps_led, on)
		return
	if _locked.has(code):
		_lock(code, down)
	if down and _lamps.has(code):
		_set_lamp(code, not lamp_lit(code))
	_show_key(code, down)


func _lock(code: int, down: bool) -> void:
	_locked[code] = down
	if _panel_lamp == null:
		return
	if _panel_lit == null:
		_panel_lit = StandardMaterial3D.new()
		_panel_lit.albedo_color = PANEL_LAMP_ON
		_panel_lit.emission_enabled = true
		_panel_lit.emission = PANEL_LAMP_ON
		_panel_lit.emission_energy_multiplier = 2.0
	_panel_lamp.material_override = _panel_lit if down else null


func _show_key(code: int, down: bool) -> void:
	var entry: Variant = _caps.get(code)
	if entry == null:
		return
	var cap := (entry as Array)[0] as Node3D
	var rest: Vector3 = (entry as Array)[1]
	if not is_instance_valid(cap):
		return
	# The pivot's -Y is the press, unless this keyboard names the way itself (PRESS_WAYS).
	var way := _press
	if PRESS_WAYS.has(keyboard):
		way = (((cap.get_parent() as Node3D).global_basis.inverse() * unit.global_basis) * (PRESS_WAYS[keyboard] as Vector3)).normalized()
	var target := rest + way * _travel if down else rest
	var running: Variant = _tweens.get(cap)
	if running is Tween and (running as Tween).is_valid():
		(running as Tween).kill()
	if not is_inside_tree():
		cap.position = target
		return
	var tw := create_tween()
	tw.tween_property(cap, "position", target, KEY_TWEEN)
	_tweens[cap] = tw


## Every key let go, CAPS LOCK back up (PUAE starts with it off): the computer went off or
## the keyboard came away from it.
func _release_all() -> void:
	var host := _host()
	for code: int in _down.keys():
		_show_key(code, false)
		if host != null and host.is_powered_on and code > 0:
			host._core_key(code, false)
	_down.clear()
	for code: int in _locked.keys():
		if not bool(_locked[code]):
			continue
		_lock(code, false)
		_show_key(code, false)
		if host != null and host.is_powered_on:
			host._core_key(code, false)
	for code: int in _toggled.keys():
		_toggled[code] = false
		_show_key(code, false)
	for code: int in _lamps:
		_set_lamp(code, false)
	AmigaKeycaps.set_caps_led(_caps_led, false)
	if not _keys.is_empty():
		print("[UnitKeyboard] %s: keys let go" % (unit.expansion_id if is_instance_valid(unit) else "?"))


func _exit_tree() -> void:
	_release_all()
