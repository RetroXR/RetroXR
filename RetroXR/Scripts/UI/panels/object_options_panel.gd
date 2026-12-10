## ObjectOptionsPanel — the menu an object gets when it has no menu of its own.
##
## Every other panel here belongs to one kind of thing and knows what to say
## about it. This one knows nothing except what it is floating over, which is
## the point: it is what a table, a trash can, a cable or a controller opens,
## and the only row on it is the one FloatingObjectPanel3D puts on every panel.
##
## Created on demand and kept as a child of its subject, so it dies with it and
## a second press finds the same instance rather than stacking a new one.
class_name ObjectOptionsPanel
extends FloatingObjectPanel3D

const PANEL_SCENE := preload("res://Scenes/UI/object_options_panel.tscn")
const NODE_NAME := "ObjectOptionsPanel"

## Clear of the object's own geometry. Measured from the top of what it draws
## rather than from its origin, because these are anything from a memory card to
## a table and a fixed offset would open inside the tall ones.
const CLEARANCE := 0.18

var _object: Node3D = null
## The rows last handed to the UI, so a frame where nothing moved lays nothing out.
var _info_drawn: Array = []
## The same for the object's choices (`options_choices()`).
var _choices_drawn: Array = []
## The same for the object's text fields (`options_text()`).
var _texts_drawn: Array = []
## How much taller than it would otherwise be the page has been made, to hold
## those rows.
var _info_px := 0.0
## The Debug tab's buttons last laid out (`debug_actions()`), and seconds until its
## facts (`debug_state()`) are read again: a few times a second, as the other
## Debug tabs do, never every frame.
var _debug_actions_drawn: Array = []
var _debug_wait := 0.0
const DEBUG_REFRESH := 0.25


## Open or close the generic menu for `obj`. Safe to call on anything: an object
## that cannot be locked gets an empty menu, which is still an honest answer to
## "what are this thing's options".
static func toggle_for(obj: Node3D, camera: Node3D) -> void:
	if not is_instance_valid(obj):
		return
	var panel := obj.get_node_or_null(NODE_NAME) as ObjectOptionsPanel
	if panel == null:
		panel = PANEL_SCENE.instantiate() as ObjectOptionsPanel
		panel.name = NODE_NAME
		obj.add_child(panel)
	if panel.visible:
		panel.hide_panel()
	else:
		panel.show_for(obj, camera)


func show_for(obj: Node3D, camera: Node3D) -> void:
	_object = obj
	_camera = camera
	global_position = _anchor()
	visible = true
	_populate()


func _anchor() -> Vector3:
	if not is_instance_valid(_object):
		return global_position
	return _object.global_position + Vector3(0, _top_offset() + CLEARANCE + _tuning_lift(), 0)


## Half the rope tuning section's height, in meters. The page is centered on the
## anchor and grows both ways, and that section is tall enough (half a meter) that
## the lower half went into the desk the cable lay on; lifting by half of it keeps
## the page's bottom where it was without the section.
func _tuning_lift() -> float:
	var vp := _ui_viewport()
	if vp == null or vp.get_child_count() == 0:
		return 0.0
	var ui := vp.get_child(0) as ObjectOptions2D
	var v := $ObjectOptionsViewport as XRToolsViewport2DIn3D
	if ui == null or v.viewport_size.y <= 0.0:
		return 0.0
	return 0.5 * ui.tuning_height() * v.screen_size.y / v.viewport_size.y


## How far above the object's origin its highest drawn point is. Zero for
## anything with no visible geometry, which puts the panel at the clearance and
## is as good a guess as any.
func _top_offset() -> float:
	var top := 0.0
	for vis: Node in _object.find_children("*", "VisualInstance3D", true, false):
		var v := vis as VisualInstance3D
		if v == self or is_ancestor_of(v):
			continue
		var aabb := v.global_transform * v.get_aabb()
		top = maxf(top, aabb.position.y + aabb.size.y - _object.global_position.y)
	return maxf(top, 0.0)


func _process(delta: float) -> void:
	super(delta)
	if visible:
		_refresh_info()


func _populate() -> void:
	var vp := _ui_viewport()
	if vp == null or vp.get_child_count() == 0:
		call_deferred("_populate")
		return
	var ui := vp.get_child(0) as ObjectOptions2D
	if ui == null:
		return
	if not _ui_connected:
		ui.close_requested.connect(hide_panel)
		ui.choice_made.connect(_on_choice_made)
		ui.text_committed.connect(_on_text_committed)
		ui.debug_action.connect(_on_debug_action)
		_ui_connected = true
	ui.populate(_display_name())
	ui.set_tuning(RopeTuning.rope_of(_object) if RopeTuning.enabled else null)
	# Anything that runs on power (an amplifier): what it runs on, and its cord.
	if is_instance_valid(_object) and _object.has_method("power_input"):
		PowerMenuRows.ensure_in(ui, _object.call("power_input") as PowerInput)
	# Its own switches (a power strip's, a subwoofer's rocker), each a row that throws it.
	if is_instance_valid(_object) and _object.has_method("menu_switches"):
		PowerMenuRows.ensure_switches_in(ui, _object.call("menu_switches"))
	# A screen that touches for a machine it is paired with (the Wii U GamePad): that
	# machine's Touch Screen section, the same one its own System tab shows.
	if is_instance_valid(_object) and _object.has_method("touch_feel_system"):
		TouchMenuRows.ensure_in(ui, _object.call("touch_feel_system") as Node)
	# Its Debug tab (R.O.B.'s): offered only to an object that has something to say there.
	ui.enable_debug(is_instance_valid(_object) and _object.has_method("debug_state"))
	_info_drawn = []
	_choices_drawn = []
	_texts_drawn = []
	_debug_actions_drawn = []
	_debug_wait = 0.0
	_refresh_info()


## A choice pressed on the page, handed to the object (`options_choose(row,
## item)`); the page shows its answer on the next frame's _refresh_info.
func _on_choice_made(row: int, item: int) -> void:
	if is_instance_valid(_object) and _object.has_method("options_choose"):
		_object.call("options_choose", row, item)


## A text written on the page, handed to the object (`options_set_text(row, text)`); the field shows what it kept on the next frame.
func _on_text_committed(row: int, text: String) -> void:
	if is_instance_valid(_object) and _object.has_method("options_set_text"):
		_object.call("options_set_text", row, text)


## A Debug tab button pressed, handed to the object (`debug_act(row, item)`); the
## facts are read again at once so the press shows.
func _on_debug_action(row: int, item: int) -> void:
	if is_instance_valid(_object) and _object.has_method("debug_act"):
		_object.call("debug_act", row, item)
	_debug_wait = 0.0


func _ui_viewport() -> SubViewport:
	return ($ObjectOptionsViewport as XRToolsViewport2DIn3D).get_node_or_null("Viewport") as SubViewport


## The object's own facts, from its `options_info()` ([caption, text] rows), for
## anything that has some. Asked again every frame the menu shows, because some
## of them move: a tape's place, if the menu is left up while the tape plays.
##
## The page is fitted only on a frame where the rows did not change. A wrapped
## label measures itself at the width it was last laid out at, and one just
## written has not been, so measuring at once can read a path a letter a line.
func _refresh_info() -> void:
	var vp := _ui_viewport()
	if vp == null or vp.get_child_count() == 0:
		return
	var ui := vp.get_child(0) as ObjectOptions2D
	if ui == null or not is_instance_valid(_object):
		return
	if ui.is_debug_shown():
		_refresh_debug(ui)
		return
	var rows: Array = []
	if _object.has_method("options_info"):
		rows = _object.call("options_info")
	if rows != _info_drawn:
		_info_drawn = rows
		ui.set_info(rows)
		return
	# What the object offers to choose, [{caption, items, selected, note}], laid
	# out again only when it changed, and measured a frame later as the rows are.
	var choices: Array = []
	if _object.has_method("options_choices"):
		choices = _object.call("options_choices")
	if choices != _choices_drawn:
		_choices_drawn = choices
		ui.set_choices(choices)
		return
	# What the object lets the player write, [{caption, text, max}]: the fields are updated in place, never under a cursor.
	var texts: Array = []
	if _object.has_method("options_text"):
		texts = _object.call("options_text")
	if texts != _texts_drawn:
		_texts_drawn = texts
		ui.set_texts(texts)
		return
	_fit_page(ui)


## The Debug tab: its buttons when they change, its facts every DEBUG_REFRESH.
func _refresh_debug(ui: ObjectOptions2D) -> void:
	var actions: Array = []
	if _object.has_method("debug_actions"):
		actions = _object.call("debug_actions")
	if actions != _debug_actions_drawn:
		_debug_actions_drawn = actions
		ui.set_debug_actions(actions)
		return
	_debug_wait -= get_process_delta_time()
	if _debug_wait <= 0.0:
		_debug_wait = DEBUG_REFRESH
		ui.set_debug(_object.call("debug_state"))
		return
	_fit_page(ui)


## As tall as what is on it, and never shorter than the page would be without
## the info rows: the authored page has room for the title and the lock row, so
## a menu with nothing to tell keeps exactly the size it always had. Fitted
## rather than grown by a guess, so a measurement taken too early mends itself.
func _fit_page(ui: ObjectOptions2D) -> void:
	var v := $ObjectOptionsViewport as XRToolsViewport2DIn3D
	var base := v.viewport_size.y - _info_px
	var want := maxf(0.0, ceilf(ui.content_height() - base))
	if want != _info_px and _grow_page(want - _info_px):
		_info_px = want


## The object's own label when it has one, otherwise its node name with the
## spawn suffix Godot appends stripped off.
func _display_name() -> String:
	for prop: String in ["display_name", "game_label", "album_label", "video_label"]:
		if prop in _object:
			var s := str(_object.get(prop))
			if s != "":
				return s
	var n := str(_object.name)
	var at := n.find("@")
	return n.substr(0, at) if at > 0 else n


func _target_node() -> Node3D:
	return _object
