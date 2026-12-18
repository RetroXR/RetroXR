## CabinetControlRows — the Cabinet Controls section of a set's System tab: every knob and
## slide its cabinet carries (a Commodore monitor's thumbwheels and VIDEO MODE, a 1084S's
## knobs and CVBS / RGB), one row each, turned from the menu as well as by hand.
##
## Found by TYPE on the cabinet (every VRKnob, and every VRSlider that is not a power
## switch), never by a list, so a mod's cabinet gets its rows with no code of its own. A
## row moves the control itself (set_value), which is what a hand does: the cabinet's own
## handler applies it (VOLUME the set's volume, VIDEO MODE the input), ObjectSync sends
## it, and the save walk keeps it. The menu ignores the control door: the door gates a
## HAND, and the menu is the remote way in.
##
## A cabinet may name its rows (`cabinet_control_labels()`: node name -> {"label",
## "positions"}, the slide's printed positions in order); otherwise a name is made from
## the node's ("KnobVHoldControl" -> "V Hold") and a slide's positions are numbered.
class_name CabinetControlRows
extends VBoxContainer

var _root: Node = null
## [control, HSlider, value label, positions] per row.
var _rows: Array = []


## The section for `root`'s controls in `ui`'s System tab, made the first time and
## refreshed after; null (and any old section removed) when it carries none.
static func ensure_in(ui: Control, root: Node) -> CabinetControlRows:
	if ui == null:
		return null
	var existing := ui.find_child("CabinetControlRows", true, false) as CabinetControlRows
	if existing != null:
		if existing._root == root and is_instance_valid(root):
			existing.refresh()
			return existing
		existing.get_parent().remove_child(existing)
		existing.queue_free()
	if root == null or not is_instance_valid(root):
		return null
	var controls := controls_of(root)
	if controls.is_empty():
		return null
	var rows := CabinetControlRows.new()
	rows.name = "CabinetControlRows"
	rows.add_theme_constant_override("separation", 4)
	rows._root = root
	PowerMenuRows._system_rows_of(ui).add_child(rows)
	rows._build(controls)
	print("[TVMenu] %s: %d cabinet control(s) on the System tab" % [root.name, controls.size()])
	return rows


## Every knob and non-power slide under `root`, in tree order (the order the cabinet built
## them: left to right on a Commodore monitor).
static func controls_of(root: Node) -> Array:
	var out: Array = []
	_walk(root, out)
	return out


static func _walk(node: Node, out: Array) -> void:
	for child: Node in node.get_children():
		if child is VRKnob:
			out.append(child)
		elif child is VRSlider and not child.is_in_group(RetroSystemModel.POWER_SWITCH_GROUP):
			out.append(child)
		_walk(child, out)


## "KnobVHoldControl" -> "V Hold", "VideoModeControl" -> "Video Mode", "RGBModeControl"
## -> "RGB Mode".
static func label_of(node_name: String) -> String:
	var bare := node_name.trim_suffix("Control").trim_prefix("Knob")
	var words := ""
	for i in bare.length():
		var c := bare[i]
		var upper := c == c.to_upper() and c != c.to_lower()
		if i > 0 and upper:
			var prev := bare[i - 1]
			var prev_lower := prev == prev.to_lower() and prev != prev.to_upper()
			var next_lower := i + 1 < bare.length() \
				and bare[i + 1] == bare[i + 1].to_lower() and bare[i + 1] != bare[i + 1].to_upper()
			# A new word at lower->Upper ("VideoMode"), and at the last capital of a run
			# that starts one ("RGBMode": RGB | Mode; "VHold": V | Hold).
			if prev_lower or next_lower:
				words += " "
		words += c
	return words.strip_edges()


func _build(controls: Array) -> void:
	add_child(MenuStyle.header("Cabinet Controls"))
	var names: Dictionary = {}
	if _root.has_method("cabinet_control_labels"):
		names = _root.call("cabinet_control_labels")
	for control: Node in controls:
		var spec: Dictionary = names.get(String(control.name), {})
		var label := str(spec.get("label", label_of(String(control.name))))
		var positions: Array = spec.get("positions", [])
		var stepped := control is VRSlider and (control as VRSlider).steps >= 2
		var parts: Array
		if stepped:
			var count := (control as VRSlider).steps
			parts = MenuStyle.slider_row(self, label, 0.0, float(count - 1), 1.0, 90)
		else:
			parts = MenuStyle.slider_row(self, label, 0.0, 1.0, 0.01, 90)
		var slider := parts[0] as HSlider
		slider.name = String(control.name) + "Row"
		_rows.append([control, slider, parts[1], positions])
		slider.value_changed.connect(_on_row_moved.bind(_rows.size() - 1))
	refresh()


## Read every control again (a hand, a peer or the set itself moved one).
func refresh() -> void:
	for i in _rows.size():
		var row: Array = _rows[i]
		var control := row[0] as Node
		if not is_instance_valid(control):
			continue
		var slider := row[1] as HSlider
		var want := _menu_value(control)
		if not is_equal_approx(slider.value, want):
			slider.set_value_no_signal(want)
		_show_value(i)


## The control's position as the row shows it: a stepped slide's position index, else 0-1.
func _menu_value(control: Node) -> float:
	if control is VRSlider:
		var s := control as VRSlider
		return roundf(s.value * float(s.steps - 1)) if s.steps >= 2 else s.value
	return (control as VRKnob).get_value()


func _show_value(i: int) -> void:
	var row: Array = _rows[i]
	var control := row[0] as Node
	var slider := row[1] as HSlider
	var lbl := row[2] as Label
	var positions: Array = row[3]
	if control is VRSlider and (control as VRSlider).steps >= 2:
		var at := int(slider.value)
		lbl.text = str(positions[at]) if at < positions.size() else "%d" % (at + 1)
	else:
		lbl.text = "%d%%" % roundi(slider.value * 100.0)


func _on_row_moved(v: float, i: int) -> void:
	var row: Array = _rows[i]
	var control := row[0] as Node
	if not is_instance_valid(control):
		return
	var value := v
	if control is VRSlider and (control as VRSlider).steps >= 2:
		value = v / float((control as VRSlider).steps - 1)
	print("[TVMenu] %s: %s -> %.2f from the menu" % [_root.name, control.name, value])
	# Through the control, as a hand turns it: its owner applies it and it is sent.
	control.call("set_value", value)
	_show_value(i)
